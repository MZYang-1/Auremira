import 'dart:math' as math;

import 'package:flutter/material.dart' hide Orientation;

import '../../core/tokens/aurea_colors.dart';
import '../../domain/models/enums.dart';

/// 牌面程序化几何 —— App 内阅读页与分享卡片**共用同一套绘制**（设计规范 §7.2、§12.1）。
///
/// 卡牌主视觉 WebP 尚未交付时，两处都回退到这里的细线几何。
/// 这样"分享出去的牌面"与"用户看到的牌面"不会出现两套实现。
///
/// Upright / Shadow 三重编码的其中两重（色调 + 几何）在这里完成；
/// 文字标签由调用方渲染（[Orientation.label]）。
void paintCardArt(
  Canvas canvas,
  Rect rect, {
  required CardCategory category,
  required bool shadow,
  required Color accent,
}) {
  // 纯黑底（便于加色混合，§7.4）
  canvas.drawRect(rect, Paint()..color = AureaColors.bgSurface);

  final stroke = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.5
    ..strokeCap = StrokeCap.round
    ..color = accent;

  final center = Offset(rect.center.dx, rect.center.dy);
  final unit = math.min(rect.width, rect.height) * 0.22;

  switch (category) {
    case CardCategory.state:
      // 水平线 + 线下一个静止圆点
      final lineY = center.dy - unit * 0.35;
      _line(
        canvas,
        stroke,
        Offset(center.dx - unit, lineY),
        Offset(center.dx + unit, lineY),
      );
      final dot = Offset(
        center.dx + (shadow ? unit * 0.35 : 0),
        center.dy + unit * 0.45,
      );
      if (shadow) {
        // 未完成：圆点只画弧，不闭合
        canvas.drawArc(
          Rect.fromCircle(center: dot, radius: unit * 0.28),
          -math.pi / 2,
          math.pi * 1.4,
          false,
          stroke,
        );
      } else {
        canvas.drawCircle(dot, unit * 0.28, stroke);
      }

    case CardCategory.action:
      // 自下而上的斜线
      final from = Offset(center.dx - unit * 0.8, center.dy + unit);
      final to = Offset(center.dx + unit * 0.8, center.dy - unit);
      if (shadow) {
        // 未完成：只画到 60%，末端留一段偏移的短线
        final mid = Offset.lerp(from, to, 0.6)!;
        _line(canvas, stroke, from, mid);
        final gapStart = Offset.lerp(from, to, 0.75)!;
        _line(canvas, stroke, gapStart, to);
      } else {
        _line(canvas, stroke, from, to);
      }

    case CardCategory.relation:
      // 两个相对称的半圆
      final r = unit * 0.7;
      final left = Rect.fromCircle(
        center: Offset(center.dx - unit * 0.45, center.dy),
        radius: r,
      );
      final right = Rect.fromCircle(
        center: Offset(center.dx + unit * 0.45, center.dy),
        radius: r,
      );
      if (shadow) {
        // 未完成：两个半圆不再相对，右侧偏移且不闭合
        canvas.drawArc(left, math.pi / 2, math.pi, false, stroke);
        canvas.drawArc(
          right.shift(Offset(0, -unit * 0.3)),
          -math.pi / 2,
          math.pi * 0.6,
          false,
          stroke,
        );
      } else {
        canvas.drawArc(left, math.pi / 2, math.pi, false, stroke);
        canvas.drawArc(right, -math.pi / 2, math.pi, false, stroke);
      }

    case CardCategory.shift:
      // 一条竖线，一个圆正在穿过它
      _line(
        canvas,
        stroke,
        Offset(center.dx, center.dy - unit),
        Offset(center.dx, center.dy + unit),
      );
      final circleCenter = Offset(
        center.dx + (shadow ? -unit * 0.75 : unit * 0.3),
        center.dy,
      );
      canvas.drawCircle(circleCenter, unit * 0.42, stroke);
  }
}

void _line(Canvas canvas, Paint paint, Offset from, Offset to) {
  canvas.drawLine(from, to, paint);
}
