import 'dart:async';

import 'package:flutter/material.dart' hide Card, Orientation;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/providers.dart';
import '../../core/tokens/aurea_colors.dart';
import '../../core/tokens/aurea_space.dart';
import '../../core/tokens/aurea_type.dart';
import '../../domain/models/card.dart';
import '../../domain/models/draw.dart';
import '../../domain/models/enums.dart';
import '../../domain/pure/reduce_motion.dart';
import '../../domain/ritual/ritual_state.dart';
import '../../stage/video/video_object_stage.dart';
import '../../stage/object_stage.dart';
import '../reading/card_face.dart';
import '../reading/reading_view.dart';

/// 主场景（前端详细设计 §9 S5）。
///
/// 阶段与界面：
/// - dormant / charging：长按蓄力
/// - revealed（未读）：牌悬浮 + `Tap to read`
/// - reading / revealed（已读完）：信件式阅读页（[ReadingView]）
/// - kept：`Lit for today.`
class RitualScreen extends ConsumerStatefulWidget {
  const RitualScreen({super.key, this.stage});

  /// 由外部注入舞台实现（轨 1 / 轨 2 / 假舞台）。测试可传入假舞台。
  final ObjectStage? stage;

  @override
  ConsumerState<RitualScreen> createState() => _RitualScreenState();
}

class _RitualScreenState extends ConsumerState<RitualScreen>
    with WidgetsBindingObserver {
  Timer? _dayWatch;
  bool _reduceMotionSynced = false;
  int _announcedQuarter = -1;

  /// 读屏是否开启（VoiceOver / TalkBack）。开启时长按改为双击触发自动蓄力。
  bool get _screenReaderOn => MediaQuery.accessibleNavigationOf(context);

  /// 解析实际生效的 Reduce Motion（系统设置 + 用户覆盖）。
  bool _effectiveReduceMotion() {
    final override =
        ref.read(experienceSettingsProvider).value?.reduceMotionMode ??
        ReduceMotionMode.system;
    return resolveReduceMotion(
      systemDisableAnimations: MediaQuery.disableAnimationsOf(context),
      override: override,
    );
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // 主场景可见时每 60 秒轻量检查是否跨日（前端详细设计 §5）
    _dayWatch = Timer.periodic(
      const Duration(seconds: 60),
      (_) => ref.read(ritualProvider.notifier).refreshForNewDay(),
    );
  }

  @override
  void dispose() {
    _dayWatch?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(ref.read(ritualProvider.notifier).refreshForNewDay());
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // 同步解析后的"减弱动效"（系统设置 + 设置页覆盖）到舞台与状态机。
    final reduce = _effectiveReduceMotion();
    if (!_reduceMotionSynced || reduce != ref.read(ritualProvider).reduceMotion) {
      _reduceMotionSynced = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          ref.read(ritualProvider.notifier).setReduceMotion(reduce);
        }
      });
    }
  }

  /// 双击自动蓄力：触发后不再有"松手"，让状态机按 [ritualChargeDurationProvider]
  /// 自然完成（3 秒），等效于长按到底。
  Future<void> _autoCharge() async {
    final controller = ref.read(ritualProvider.notifier);
    await controller.pressStart();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(ritualProvider);
    final stageController = ref.watch(stageProvider);
    final draw = state.todayDraw;
    final unkept = draw != null && !draw.isKept;

    // revealed 有两个含义：读之前（等待点击）与读之后（可收下）
    final showReading =
        unkept && (state.phase == RitualPhase.reading || state.readingCompleted);
    final showRevealedCard = unkept &&
        state.phase == RitualPhase.revealed &&
        !state.readingCompleted;

    // 画质档位变化时同步给舞台（立即降档、延迟升档的决策在 deviceTierProvider 里）
    ref.listen(deviceTierProvider, (previous, next) {
      if (previous != next) {
        ref.read(ritualProvider.notifier).setRenderTier(next);
      }
    });
    // 设置页改了 Reduce Motion 覆盖后，立即重算并同步（无需重启 App）
    ref.listen(experienceSettingsProvider, (_, _) {
      if (!mounted) return;
      ref
          .read(ritualProvider.notifier)
          .setReduceMotion(_effectiveReduceMotion());
    });

    final screenReader = _screenReaderOn;
    final canCharge = state.phase == RitualPhase.dormant;

    return Scaffold(
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        // 读屏开启时：双击触发自动蓄力（3 秒自动完成），
        // 否则 VoiceOver 用户无法完成"长按"这一核心流程（§14）
        onDoubleTap: screenReader && canCharge
            ? () => unawaited(_autoCharge())
            : null,
        onLongPressStart: !screenReader && canCharge
            ? (_) => ref.read(ritualProvider.notifier).pressStart()
            : null,
        onLongPressEnd: screenReader
            ? null
            : (_) => ref.read(ritualProvider.notifier).pressCancel(),
        // 移动超过 12pt 视为拖拽 → 取消蓄力（设计规范 §S5 手势冲突处理）
        onLongPressMoveUpdate: (details) {
          if (details.localOffsetFromOrigin.distance > 12) {
            unawaited(ref.read(ritualProvider.notifier).pressCancel());
          }
        },
        // 牌已揭晓但未读：点击开始阅读
        onTap: showRevealedCard
            ? () => unawaited(ref.read(ritualProvider.notifier).readingStarted())
            : null,
        child: Stack(
          children: [
            Positioned.fill(
              // 舞台语义化（§14）：读屏用户需知道灵物状态与如何激活。
              // 双击自动蓄力是长按的替代路径，所以按钮标签明确说"double tap"。
              child: Semantics(
                label: _stageSemanticsLabel(state, screenReader),
                button: screenReader && canCharge,
                enabled: canCharge,
                child: widget.stage ?? VideoObjectStage(controller: stageController),
              ),
            ),
            if (screenReader && state.phase == RitualPhase.charging)
              Positioned.fill(
                child: _ChargeAnnouncement(
                  charge: state.charge,
                  lastQuarter: _announcedQuarter,
                  onQuarter: (q) => _announcedQuarter = q,
                ),
              ),
            if (showRevealedCard)
              Positioned.fill(
                child: _RevealedPrompt(draw: draw),
              ),
            if (showReading)
              Positioned.fill(
                child: ReadingView(
                  draw: draw,
                  onShare: () => context.push('/share'),
                ),
              ),
            // 顶栏：阅读页/已读时隐藏，避免与信件式版式重叠、遮挡按钮
            if (!showReading)
              Positioned(
                left: AureaSpace.s5,
                right: AureaSpace.s5,
                top: MediaQuery.paddingOf(context).top + AureaSpace.s3,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Semantics(
                      button: true,
                      label: 'Settings',
                      child: IconButton(
                        icon: const Icon(
                          Icons.settings_outlined,
                          color: AureaColors.textSecondary,
                        ),
                        onPressed: () => context.push('/settings'),
                        tooltip: 'Settings',
                      ),
                    ),
                    Semantics(
                      button: true,
                      label: 'Collection',
                      child: IconButton(
                        icon: const Icon(
                          Icons.grid_view_outlined,
                          color: AureaColors.textSecondary,
                        ),
                        onPressed: () => context.push('/collection'),
                        tooltip: 'Collection',
                      ),
                    ),
                  ],
                ),
              ),
            Positioned(
              left: 0,
              right: 0,
              bottom: MediaQuery.paddingOf(context).bottom + AureaSpace.s10,
              child: _HintLine(state: state, awaitingRead: showRevealedCard),
            ),
            if (state.error != null)
              Positioned(
                left: AureaSpace.s5,
                right: AureaSpace.s5,
                top: MediaQuery.paddingOf(context).top + AureaSpace.s5,
                child: Text(
                  'Something went wrong. Please try again.',
                  textAlign: TextAlign.center,
                  style: AureaType.caption.copyWith(
                    color: AureaColors.stateError,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// 舞台的无障碍标签（§14）。
///
/// - 休眠："Your object, Ember, resting. Double tap and hold to light it."
/// - 蓄力：朗读当前百分比（进度更新由 [_ChargeAnnouncement] 负责）
/// - 已揭晓/已读：说明下一步动作
String _stageSemanticsLabel(RitualState state, bool screenReader) {
  final name = state.objectId;
  return switch (state.phase) {
    RitualPhase.dormant => screenReader
        ? 'Your object, $name, resting. Double tap and hold to light it.'
        : 'Your object, $name, resting. Press and hold to light it.',
    RitualPhase.charging => 'Charging, ${(state.charge * 100).round()} percent.',
    RitualPhase.kept => 'Lit for today.',
    _ => 'Your object, $name.',
  };
}

/// 蓄力进度朗读：每 25% 一次（§14），避免每帧播报。
class _ChargeAnnouncement extends StatelessWidget {
  const _ChargeAnnouncement({
    required this.charge,
    required this.lastQuarter,
    required this.onQuarter,
  });

  final double charge;
  final int lastQuarter;
  final ValueChanged<int> onQuarter;

  @override
  Widget build(BuildContext context) {
    final quarter = (charge * 4).floor().clamp(0, 4);
    if (quarter != lastQuarter) onQuarter(quarter);
    final percent = (charge * 100).round();
    return Semantics(
      liveRegion: true,
      label: 'Charging, $percent percent.',
      child: const SizedBox.expand(),
    );
  }
}

class _HintLine extends StatelessWidget {
  const _HintLine({required this.state, required this.awaitingRead});

  final RitualState state;
  final bool awaitingRead;

  @override
  Widget build(BuildContext context) {
    final text = switch (state.phase) {
      RitualPhase.dormant => 'Press and hold',
      RitualPhase.revealed when awaitingRead => 'Tap to read',
      RitualPhase.kept => 'Lit for today.',
      _ => null,
    };
    if (text == null) return const SizedBox.shrink();
    return Text(
      text,
      textAlign: TextAlign.center,
      style: AureaType.uiSmall.copyWith(color: AureaColors.textSecondary),
    );
  }
}

/// 牌已揭晓、尚未开始阅读：牌悬浮在灵物下方，等待点击。
///
/// 牌面由 UI 层渲染（与阅读页同一位置，切换时不会跳）。
class _RevealedPrompt extends ConsumerWidget {
  const _RevealedPrompt({required this.draw});

  final Draw draw;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final deckAsync = ref.watch(deckProvider);
    final Card? card = switch (deckAsync) {
      AsyncData(:final value) => value.cardById(draw.cardId),
      _ => null,
    };
    if (card == null) return const SizedBox.shrink();

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AureaSpace.pageInset,
          vertical: AureaSpace.s5,
        ),
        child: Align(
          alignment: Alignment.topCenter,
          child: CardFace(card: card, orientation: draw.orientation),
        ),
      ),
    );
  }
}
