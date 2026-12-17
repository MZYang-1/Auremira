import 'package:flutter/animation.dart';
import 'package:flutter/foundation.dart';

/// 间距、圆角与动效 token —— 唯一来源：《Aurea-设计系统与动效规范.md》§4、§9。
@immutable
class AureaSpace {
  const AureaSpace._();

  static const double s1 = 4;
  static const double s2 = 8;
  static const double s3 = 12;
  static const double s4 = 16;
  static const double s5 = 24;
  static const double s6 = 32;
  static const double s8 = 48;
  static const double s10 = 64;

  /// 页面左右边距
  static const double pageInset = 24;

  /// 灵物视觉重心：屏幕高度 42% 处（偏上，给底部文案留空间）
  static const double objectCenterRatio = 0.42;
}

@immutable
class AureaRadius {
  const AureaRadius._();

  static const double pill = 28;
  static const double sheet = 28;
  static const double group = 16;
  static const double input = 0;
}

@immutable
class AureaMotion {
  const AureaMotion._();

  // ---- 曲线 ----
  static const Cubic emphasized = Cubic(0.2, 0.0, 0.0, 1.0);
  static const Cubic decelerate = Cubic(0.05, 0.7, 0.1, 1.0);
  static const Cubic accelerate = Cubic(0.3, 0.0, 0.8, 0.15);
  static const Cubic standard = Cubic(0.2, 0.0, 0.0, 1.0);

  /// 休眠呼吸（近似正弦）
  static const Cubic breath = Cubic(0.45, 0.05, 0.55, 0.95);

  // ---- 时长 ----
  static const Duration instant = Duration(milliseconds: 80);
  static const Duration short = Duration(milliseconds: 160);
  static const Duration medium = Duration(milliseconds: 280);
  static const Duration long = Duration(milliseconds: 480);
  static const Duration xlong = Duration(milliseconds: 720);
  static const Duration bloom = Duration(milliseconds: 2400);

  /// 蓄力时长 —— 不可改（设计规范 §9.2）
  static const Duration ritual = Duration(seconds: 3);

  /// 休眠呼吸周期
  static const Duration breathCycle = Duration(seconds: 6);

  /// 点亮（蓄力完成后的光扩散）
  static const Duration ignite = Duration(milliseconds: 400);
}
