import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../core/clock.dart';
import '../../core/result.dart';
import '../../core/tokens/aurea_space.dart';
import '../../platform/haptics.dart';
import '../../stage/object_stage_controller.dart';
import '../../stage/object_state.dart';
import '../models/draw.dart';
import '../pure/daily_gate.dart';
import '../pure/draw_engine.dart';
import '../pure/reading_gate.dart';
import '../services/ritual_repository.dart';
import 'ritual_event.dart';
import 'ritual_state.dart';

/// 仪式状态机（前端详细设计 §4）。
///
/// **唯一真源**：UI 只发事件，舞台只跟随。
/// 蓄力进度由本控制器驱动（对 M0 示例的修订，见附录 A）。
class RitualController extends Notifier<RitualState> {
  Timer? _ticker;
  Stopwatch? _stopwatch;

  @override
  RitualState build() {
    ref.onDispose(_cancelTicker);
    return const RitualState.initial();
  }

  // ---- 依赖 ----
  ObjectStageController get _stage => ref.read(stageProvider);
  AureaHaptics get _haptics => ref.read(hapticsProvider);
  RitualRepository get _repo => ref.read(ritualRepositoryProvider);
  Clock get _clock => ref.read(clockProvider);

  /// 蓄力时长。生产固定 3 秒；测试可覆盖为极短时长。
  Duration get _chargeDuration => ref.read(ritualChargeDurationProvider);

  // ---- 生命周期 ----

  /// 启动/恢复时调用：读档案、设置灵物、恢复今日状态。
  Future<void> initialize() async {
    try {
      final seed = await _repo.profileSeed();
      final objectId = await _repo.currentObjectId();
      await _stage.setObject(objectId, seed: seed);

      final today = DailyGate.dateKey(_clock.now());
      final existing = await _repo.drawForDate(today);

      if (existing == null) {
        state = state.copyWith(
          phase: RitualPhase.dormant,
          charge: 0,
          objectId: objectId,
          seed: seed,
          clearTodayDraw: true,
          clearReadingStartedAt: true,
          readingCompleted: false,
          clearError: true,
        );
        return;
      }

      // 今日已完成：舞台恢复为已点亮。
      // 注：`completeCharge()` 在此被用作"恢复已点亮态"，
      // 不播放蓄力过程（两条轨的实现需保证 dormant → lit 可直接跳转）。
      await _stage.completeCharge();
      state = state.copyWith(
        phase: existing.isKept ? RitualPhase.kept : RitualPhase.revealed,
        charge: 1,
        objectId: objectId,
        seed: seed,
        todayDraw: existing,
        // 恢复场景无法知道用户是否读过：文案是确定的，直接视为已读完，
        // 否则会出现"必须重读一遍才能收下"的卡死状态。
        // dwellMs 无法还原，因此不写 readingStartedAtMs。
        clearReadingStartedAt: true,
        readingCompleted: !existing.isKept,
        clearError: true,
      );
    } catch (e) {
      state = state.copyWith(
        error: AppError(code: 'ritual_init_failed', message: '$e', cause: e),
      );
    }
  }

  /// 跨日检查。App 启动、`resumed`、主场景每 60 秒调用一次。
  Future<void> refreshForNewDay() async {
    final now = _clock.now();
    if (DailyGate.canDraw(now: now, lastDraw: state.todayDraw)) {
      await dispatch(const DayRolledOver());
    }
  }

  // ---- 事件入口 ----

  Future<void> pressStart() => dispatch(const PressStarted());

  Future<void> pressCancel() => dispatch(const PressCancelled());

  /// 用户点击卡牌开始阅读（主文案开始浮现）。
  Future<void> readingStarted() => dispatch(const ReadingStarted());

  /// UI 上报"所有行已浮现"。**最短停留 3s 由状态机强制**，
  /// 动画被点击加速跳过也不会绕过（前端详细设计 §9 S6）。
  Future<void> completeReading() async {
    if (state.phase != RitualPhase.reading) return;
    final startedAt = state.readingStartedAtMs;
    final draw = state.todayDraw;
    if (startedAt != null) {
      final remaining = ReadingGate.remaining(
        startedAtMs: startedAt,
        nowMs: _clock.now().millisecondsSinceEpoch,
        minDwell: ref.read(readingMinDwellProvider),
      );
      if (remaining > Duration.zero) {
        await Future<void>.delayed(remaining);
        // 等待期间可能已跨日重置或被收下
        if (state.phase != RitualPhase.reading ||
            state.todayDraw?.localDate != draw?.localDate) {
          return;
        }
      }
    }
    await dispatch(const ReadingCompleted());
  }

  /// 收下今日的牌。未读完（[RitualState.readingCompleted] 为 false）时静默忽略。
  Future<void> keepCard() => dispatch(const CardKept());

  Future<void> switchObject(String objectId) =>
      dispatch(ObjectSwitched(objectId));

  /// 事件分发。非法迁移静默丢弃（前端详细设计 §4.3）。
  Future<void> dispatch(RitualEvent event) async {
    switch (event) {
      case PressStarted():
        if (state.phase == RitualPhase.dormant) _beginCharge();

      case PressCancelled():
        if (state.phase == RitualPhase.charging) await _cancelCharge();

      case ChargeCompleted():
        if (state.phase == RitualPhase.charging) await _completeCharge();

      case CardRevealed():
        if (state.phase == RitualPhase.drawing) {
          state = state.copyWith(phase: RitualPhase.revealed);
        }

      case ReadingStarted():
        if (state.phase == RitualPhase.revealed && !state.readingCompleted) {
          state = state.copyWith(
            phase: RitualPhase.reading,
            readingStartedAtMs: _clock.now().millisecondsSinceEpoch,
          );
        }

      case ReadingCompleted():
        if (state.phase == RitualPhase.reading) {
          state = state.copyWith(
            phase: RitualPhase.revealed,
            readingCompleted: true,
          );
        }

      case CardKept():
        await _keepCard();

      case DayRolledOver():
        await _resetForNewDay();

      case ObjectSwitched():
        await _switchObject(event.objectId);
    }
  }

  // ---- 迁移实现 ----

  void _beginCharge() {
    _cancelTicker();
    final totalMs = _chargeDuration.inMilliseconds < 1
        ? 1
        : _chargeDuration.inMilliseconds;

    _stage.beginCharge();
    state = state.copyWith(
      phase: RitualPhase.charging,
      charge: 0,
      clearError: true,
    );
    unawaited(_haptics.startRamp());

    // 用 Stopwatch 而不是累加增量：避免定时器漂移导致 3 秒不准确
    final sw = Stopwatch()..start();
    _stopwatch = sw;
    _ticker = Timer.periodic(const Duration(milliseconds: 16), (_) {
      final value = (sw.elapsedMilliseconds / totalMs).clamp(0.0, 1.0);
      state = state.copyWith(charge: value);
      _stage.updateCharge(value);
      unawaited(_haptics.updateIntensity(value));
      if (value >= 1.0) {
        _cancelTicker();
        unawaited(dispatch(const ChargeCompleted()));
      }
    });
  }

  Future<void> _cancelCharge() async {
    _cancelTicker();
    await _haptics.stop();
    await _stage.cancelCharge();
    state = state.copyWith(phase: RitualPhase.dormant, charge: 0);
  }

  Future<void> _completeCharge() async {
    state = state.copyWith(phase: RitualPhase.igniting, charge: 1);
    await _haptics.stop();
    await _haptics.impact(AureaImpact.heavy);
    await _stage.completeCharge();
    await Future<void>.delayed(AureaMotion.ignite);
    await _drawAndBloom();
  }

  Future<void> _drawAndBloom() async {
    state = state.copyWith(phase: RitualPhase.drawing);
    try {
      final today = DailyGate.dateKey(_clock.now());
      // 并发/竞态保护：若已有记录（唯一索引兜底），直接复用
      final existing = await _repo.drawForDate(today);
      final Draw draw;
      if (existing != null) {
        draw = existing;
      } else {
        final deck = await ref.read(deckProvider.future);
        draw = DrawEngine.draw(
          profileSeed: state.seed,
          localDate: today,
          recentCardIds: await _repo.recentCardIds(beforeDate: today),
          recentRegisters: await _repo.recentRegisters(beforeDate: today),
          objectId: state.objectId,
          drawnAtMs: _clock.now().millisecondsSinceEpoch,
          deck: deck,
        );
        // 先落库再播绽放：崩溃不会丢牌，重复插入由唯一索引拒绝
        await _repo.saveDraw(draw);
      }
      state = state.copyWith(
        todayDraw: draw,
        clearReadingStartedAt: true,
        readingCompleted: false,
      );
      await _stage.playBloom();
      await dispatch(const CardRevealed());
    } catch (e) {
      state = state.copyWith(
        phase: RitualPhase.kept,
        error: AppError(code: 'draw_failed', message: '$e', cause: e),
      );
    }
  }

  Future<void> _keepCard() async {
    final draw = state.todayDraw;
    if (draw == null) return;
    if (state.phase != RitualPhase.revealed &&
        state.phase != RitualPhase.reading) {
      return;
    }
    // 阅读闸门：全部行浮现 + 停留 ≥3s 之后才允许收下
    if (!state.readingCompleted || draw.isKept) return;

    final nowMs = _clock.now().millisecondsSinceEpoch;
    // dwellMs = 主文案开始显示 → 点击 Keep（设计规范 §9 S6）
    final startedAt = state.readingStartedAtMs;
    if (startedAt != null && nowMs > startedAt) {
      await _repo.addReadingDwell(
        localDate: draw.localDate,
        dwellMs: nowMs - startedAt,
      );
    }
    await _repo.markKept(localDate: draw.localDate, keptAtMs: nowMs);
    await _haptics.impact(AureaImpact.medium);
    state = state.copyWith(
      phase: RitualPhase.kept,
      todayDraw: draw.copyWith(keptAtMs: nowMs),
    );
  }

  Future<void> _resetForNewDay() async {
    _cancelTicker();
    await _stage.reset();
    state = state.copyWith(
      phase: RitualPhase.dormant,
      charge: 0,
      clearTodayDraw: true,
      clearReadingStartedAt: true,
      readingCompleted: false,
      clearError: true,
    );
  }

  Future<void> _switchObject(String objectId) async {
    if (objectId == state.objectId) return;
    await _repo.setCurrentObjectId(objectId);
    await _stage.setObject(objectId, seed: state.seed);
    state = state.copyWith(objectId: objectId);
  }

  /// 同步系统"减弱动效"设置到舞台
  void setReduceMotion(bool value) {
    _stage.setReduceMotion(value);
    state = state.copyWith(reduceMotion: value);
  }

  /// 同步画质档位到舞台
  void setRenderTier(RenderTier tier) => _stage.setRenderTier(tier);

  void _cancelTicker() {
    _ticker?.cancel();
    _ticker = null;
    _stopwatch?.stop();
    _stopwatch = null;
  }
}
