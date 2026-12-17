import 'package:flutter/material.dart';

/// 色彩 token —— 唯一来源：《Aurea-设计系统与动效规范.md》§2。
///
/// 业务代码禁止写颜色字面量，一律引用本类。
/// 全程深色，不提供浅色模式。
@immutable
class AureaColors {
  const AureaColors._();

  // ---- 基础 ----
  static const Color bgVoid = Color(0xFF050506);
  static const Color bgSurface = Color(0xFF0C0C0F);
  static const Color bgElevated = Color(0xFF141418);

  /// 8% 白，用于分隔线
  static const Color lineHairline = Color(0x14FFFFFF);

  /// 16% 白，用于输入框未聚焦
  static const Color lineStrong = Color(0x29FFFFFF);

  // ---- 金色（品牌主色，三档）----
  static const Color goldCore = Color(0xFFE6C27A);
  static const Color goldBright = Color(0xFFF6E2AE);
  static const Color goldDeep = Color(0xFF9A7B3F);

  // ---- 文字 ----
  static const Color textPrimary = Color(0xFFF4F1EA);

  /// 62% —— 对比度约 8:1
  static const Color textSecondary = Color(0x9EF4F1EA);

  /// 38% —— 对比度约 4.6:1，**仅用于非必要信息**（版本号、法务小字）
  static const Color textTertiary = Color(0x61F4F1EA);

  static const Color textOnGold = Color(0xFF0A0A0C);

  // ---- 语义 ----
  /// 向光面：暖金
  static const Color accentUpright = goldCore;

  /// 阴影面：冷灰蓝
  static const Color accentShadow = Color(0xFF8E9BB8);

  static const Color stateError = Color(0xFFD9705B);
  static const Color stateSuccess = Color(0xFF7FB69A);

  /// 遮罩（Bottom Sheet 背景）
  static const Color scrim = Color(0x99000000);
}
