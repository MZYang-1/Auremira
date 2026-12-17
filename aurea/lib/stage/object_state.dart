import 'package:flutter/foundation.dart';

/// 灵物场景的阶段。UI 层与 3D/视频视图之间唯一的语义契约。
///
/// **保持与 M0 交接单一致**——两条轨的实现不需要改签名，只需补方法
/// （见《前端详细设计》附录 A）。
enum ObjectPhase {
  /// 休眠态：暗、缓慢呼吸、无光
  dormant,

  /// 蓄力中：长按过程中，charge 从 0 走到 1
  charging,

  /// 已点亮：稳定发光、粒子活跃、缓慢自转
  lit,

  /// 绽放：抽牌瞬间的光爆，持续 2–3 秒
  blooming,

  /// 牌已揭晓：卡牌悬浮在灵物旁
  revealed,
}

/// 画质档位（前端详细设计 §13.1）。
enum RenderTier {
  /// iPhone 12 及以上：4000 粒子 / 60fps / 全特效
  high,

  /// iPhone X–11：2000 粒子 / 关闭屏幕空间扭曲
  medium,

  /// 更低机型 / 低电量 / 热状态 serious+：1000 粒子 / 30fps / 关闭 bloom
  low,
}

@immutable
class ObjectState {
  const ObjectState({
    required this.phase,
    required this.charge,
    required this.objectId,
    required this.seed,
    this.reduceMotion = false,
    this.tier = RenderTier.high,
  });

  final ObjectPhase phase;

  /// 长按蓄力进度，0.0–1.0。charging 阶段由 [ObjectStageController] 的调用方驱动
  final double charge;

  /// 灵物标识：'ember' | 'tide' | 'orbit' | ...
  final String objectId;

  /// 生日哈希，决定色调与结构变体。同一生日永远得到同一变体
  final int seed;

  /// 系统"减弱动效"开启时为 true，视图应降级为淡入淡出
  final bool reduceMotion;

  final RenderTier tier;

  ObjectState copyWith({
    ObjectPhase? phase,
    double? charge,
    String? objectId,
    int? seed,
    bool? reduceMotion,
    RenderTier? tier,
  }) {
    return ObjectState(
      phase: phase ?? this.phase,
      charge: charge ?? this.charge,
      objectId: objectId ?? this.objectId,
      seed: seed ?? this.seed,
      reduceMotion: reduceMotion ?? this.reduceMotion,
      tier: tier ?? this.tier,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is ObjectState &&
      other.phase == phase &&
      other.charge == charge &&
      other.objectId == objectId &&
      other.seed == seed &&
      other.reduceMotion == reduceMotion &&
      other.tier == tier;

  @override
  int get hashCode =>
      Object.hash(phase, charge, objectId, seed, reduceMotion, tier);
}
