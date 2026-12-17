import 'package:flutter/foundation.dart';

import '../../core/result.dart';
import '../models/draw.dart';

/// 仪式业务阶段（前端详细设计 §4.1）。
///
/// **业务状态是唯一真源，舞台（[ObjectPhase]）是它的视图。**
/// 两者映射见 §4.3。
enum RitualPhase {
  /// 今日尚未进行仪式：灵物休眠
  dormant,

  /// 用户正在长按，charge 0→1
  charging,

  /// 蓄力完成，光从核心扩散（约 400ms）
  igniting,

  /// 抽牌：卡牌从灵物中浮出并翻转
  drawing,

  /// 牌已揭晓，悬浮，等待用户开始阅读
  revealed,

  /// 用户正在阅读指引（文案逐行浮现）
  reading,

  /// 已收下：牌飞入收藏，灵物保持已点亮
  kept,
}

@immutable
class RitualState {
  const RitualState({
    required this.phase,
    required this.charge,
    required this.objectId,
    required this.seed,
    this.todayDraw,
    this.readingStartedAtMs,
    this.readingCompleted = false,
    this.reduceMotion = false,
    this.error,
  });

  const RitualState.initial()
    : phase = RitualPhase.dormant,
      charge = 0,
      objectId = 'ember',
      seed = 0,
      todayDraw = null,
      readingStartedAtMs = null,
      readingCompleted = false,
      reduceMotion = false,
      error = null;

  final RitualPhase phase;

  /// 蓄力进度 0..1。**高频变化（60Hz），页面只应局部订阅**
  final double charge;

  /// 今日抽牌结果（revealed/reading/kept 时非空）
  final Draw? todayDraw;

  /// 主文案开始浮现的时刻（`ReadingStarted` 时写入），用于计算 dwellMs
  final int? readingStartedAtMs;

  /// 阅读已完成（全部行已浮现 + 最短停留已满足）。
  ///
  /// `revealed` 阶段有两个含义：读之前（等待点击）与读之后（可收下），
  /// 靠这个标志区分；**未完成时 `Keep it` 不可用**。
  final bool readingCompleted;

  /// 当前灵物
  final String objectId;

  /// 灵物变体种子
  final int seed;

  final bool reduceMotion;

  /// 面向开发者的错误；用户可见文案由 UI 层决定
  final AppError? error;

  bool get isLitToday => todayDraw != null;

  /// 是否处于不可交互的过渡阶段（防误触）
  bool get isTransitioning =>
      phase == RitualPhase.igniting || phase == RitualPhase.drawing;

  RitualState copyWith({
    RitualPhase? phase,
    double? charge,
    Draw? todayDraw,
    int? readingStartedAtMs,
    bool? readingCompleted,
    String? objectId,
    int? seed,
    bool? reduceMotion,
    AppError? error,
    bool clearError = false,
    bool clearTodayDraw = false,
    bool clearReadingStartedAt = false,
  }) {
    return RitualState(
      phase: phase ?? this.phase,
      charge: charge ?? this.charge,
      // todayDraw 可空，`??` 无法表达"清空"，必须显式给开关
      todayDraw: clearTodayDraw ? null : (todayDraw ?? this.todayDraw),
      readingStartedAtMs: clearReadingStartedAt
          ? null
          : (readingStartedAtMs ?? this.readingStartedAtMs),
      readingCompleted: readingCompleted ?? this.readingCompleted,
      objectId: objectId ?? this.objectId,
      seed: seed ?? this.seed,
      reduceMotion: reduceMotion ?? this.reduceMotion,
      error: clearError ? null : (error ?? this.error),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is RitualState &&
      other.phase == phase &&
      other.charge == charge &&
      other.todayDraw == todayDraw &&
      other.readingStartedAtMs == readingStartedAtMs &&
      other.readingCompleted == readingCompleted &&
      other.objectId == objectId &&
      other.seed == seed &&
      other.reduceMotion == reduceMotion &&
      other.error == error;

  @override
  int get hashCode => Object.hash(
    phase,
    charge,
    todayDraw,
    readingStartedAtMs,
    readingCompleted,
    objectId,
    seed,
    reduceMotion,
    error,
  );
}
