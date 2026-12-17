import 'package:flutter/material.dart';

import 'aurea_colors.dart';

/// 字体与字号阶梯 —— 唯一来源：《Aurea-设计系统与动效规范.md》§3。
///
/// 字体族：
/// - 衬线 Cormorant Garamond（OFL 1.1）
/// - 无衬线 Inter（OFL 1.1）
///
/// 字体文件尚未入包时，Flutter 会回退到系统字体，应用仍可运行；
/// 字体文件放入 `assets/fonts/` 并在 pubspec 声明后自动生效。
/// 入包时必须同时保留两份 `OFL.txt`。
@immutable
class AureaType {
  const AureaType._();

  static const String serif = 'Cormorant Garamond';
  static const String sans = 'Inter';

  /// 动态字号缩放上限：再大会破坏信件式排版（设计规范 §3.3）
  static const double maxScale = 1.4;

  static const TextStyle display = TextStyle(
    fontFamily: serif,
    fontSize: 44,
    height: 48 / 44,
    letterSpacing: -0.4,
    fontWeight: FontWeight.w400,
    color: AureaColors.textPrimary,
  );

  static const TextStyle title = TextStyle(
    fontFamily: serif,
    fontSize: 32,
    height: 38 / 32,
    letterSpacing: -0.3,
    fontWeight: FontWeight.w400,
    color: AureaColors.textPrimary,
  );

  /// 主文案 —— 产品主角，不要为了塞内容而缩小（设计规范 §3.2）
  static const TextStyle reading = TextStyle(
    fontFamily: serif,
    fontSize: 26,
    height: 36 / 26,
    letterSpacing: -0.2,
    fontWeight: FontWeight.w400,
    color: AureaColors.textPrimary,
  );

  /// 牌名 —— 衬线、全大写、字距 +1.2（设计规范 §9 S6）。
  ///
  /// 与 [micro] 的区别：micro 是无衬线小标签（UPRIGHT / SHADOW），
  /// 牌名是衬线、字号更大的"第二标题"。
  static const TextStyle cardName = TextStyle(
    fontFamily: serif,
    fontSize: 20,
    height: 26 / 20,
    letterSpacing: 1.2,
    fontWeight: FontWeight.w500,
    color: AureaColors.textPrimary,
  );

  static const TextStyle action = TextStyle(
    fontFamily: serif,
    fontSize: 20,
    height: 30 / 20,
    letterSpacing: -0.1,
    fontWeight: FontWeight.w400,
    color: AureaColors.textSecondary,
  );

  static const TextStyle ui = TextStyle(
    fontFamily: sans,
    fontSize: 17,
    height: 24 / 17,
    fontWeight: FontWeight.w500,
    color: AureaColors.textPrimary,
  );

  static const TextStyle uiSmall = TextStyle(
    fontFamily: sans,
    fontSize: 15,
    height: 20 / 15,
    fontWeight: FontWeight.w400,
    color: AureaColors.textSecondary,
  );

  static const TextStyle caption = TextStyle(
    fontFamily: sans,
    fontSize: 13,
    height: 18 / 13,
    letterSpacing: 0.1,
    fontWeight: FontWeight.w400,
    color: AureaColors.textTertiary,
  );

  /// 全大写标签（UPRIGHT / SHADOW / CURRENT），字距 +1.2
  static const TextStyle micro = TextStyle(
    fontFamily: sans,
    fontSize: 11,
    height: 14 / 11,
    letterSpacing: 1.2,
    fontWeight: FontWeight.w500,
    color: AureaColors.goldCore,
  );
}
