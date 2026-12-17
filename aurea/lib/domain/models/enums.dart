/// 领域枚举。全部为纯 Dart，不依赖 Flutter。
library;

/// 牌类别（PRD §6.2）：State 16 / Action 12 / Relation 10 / Shift 10
enum CardCategory {
  state,
  action,
  relation,
  shift;

  static CardCategory? fromWire(String value) {
    for (final c in CardCategory.values) {
      if (c.name == value) return c;
    }
    return null;
  }

  /// 设计规范 §7.2 的视觉语言说明，用于牌面与文档对照
  String get visualLanguage => switch (this) {
    CardCategory.state => '单一几何体',
    CardCategory.action => '方向性线条',
    CardCategory.relation => '两个几何体的关系',
    CardCategory.shift => '形变过渡',
  };
}

/// 牌面朝向。
///
/// **不使用"正位/逆位"**——倒置是塔罗的占卜符号，会把产品拉回占卜类（PRD §6.3）。
enum Orientation {
  upright,
  shadow;

  static Orientation? fromWire(String value) {
    for (final o in Orientation.values) {
      if (o.name == value) return o;
    }
    return null;
  }

  String get label => switch (this) {
    Orientation.upright => 'UPRIGHT',
    Orientation.shadow => 'SHADOW',
  };
}

/// 语气寄存器（文案体系 §2）。
///
/// 三种写法不是换词，是换视角。分配规则见 [RegisterPicker]。
enum Register {
  blunt,
  hushed,
  bright;

  static Register? fromWire(String value) {
    for (final r in Register.values) {
      if (r.name == value) return r;
    }
    return null;
  }
}

/// Reduce Motion 覆盖（§7.3 `reduce_motion_override`）。
///
/// wire 值用 `enum.name`（'system'/'on'/'off'），不写字面量（R21）。
enum ReduceMotionMode {
  system,
  on,
  off;

  static ReduceMotionMode fromWire(String? value) {
    for (final m in ReduceMotionMode.values) {
      if (m.name == value) return m;
    }
    return ReduceMotionMode.system;
  }
}
