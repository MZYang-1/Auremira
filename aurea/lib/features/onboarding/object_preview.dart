import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/tokens/aurea_colors.dart';
import '../../domain/pure/seed.dart';

/// 灵物预览（Onboarding S1/S3、收藏架 S8 用）。
///
/// 素材（静帧 WebP）未入包时用程序化绘制兜底：细金线几何 + 随 seed 变化的结构，
/// 保证版式与"这是我的"变体感在素材到位前就能验证。
/// 内置三种绘制，按 `variantOfSeed(seed)` 选择；不做 8 种一一对应（那是美术的活）。
class ObjectPreview extends StatelessWidget {
  const ObjectPreview({
    super.key,
    required this.objectId,
    required this.seed,
    this.size = 160,
    this.glow = false,
  });

  final String objectId;
  final int seed;
  final double size;

  /// 是否显示点亮辉光（S3 的 600ms lit 预览）
  final bool glow;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'object preview, $objectId',
      image: true,
      child: SizedBox(
        width: size,
        height: size,
        child: CustomPaint(
          painter: _ObjectPainter(
            objectId: objectId,
            // 灵物形态必须由 objectId 区分，否则收藏架 8 个灵物长一样；
            // seed 只决定同一灵物的细节变体（生日哈希，发布后稳定）。
            variant: objectVariant(objectId, seed),
            glow: glow,
          ),
        ),
      ),
    );
  }
}

/// 形态由 objectId 决定，seed 只做细节微调。
/// 用字符串 hash 而非 `objectId.hashCode`——后者每次启动不同，会让预览闪烁。
int objectVariant(String objectId, int seed) {
  var hash = 0;
  for (final code in objectId.codeUnits) {
    hash = ((hash << 5) - hash + code) & 0x7FFFFFFF;
  }
  return (hash + variantOfSeed(seed)) % 5;
}

class _ObjectPainter extends CustomPainter {
  _ObjectPainter({
    required this.objectId,
    required this.variant,
    required this.glow,
  });

  final String objectId;
  final int variant;
  final bool glow;

  static const int _variantCount = 5;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) * 0.36;

    // 辉光：点亮态比休眠态亮
    if (glow) {
      canvas.drawCircle(
        center,
        radius * 1.7,
        Paint()
          ..shader = RadialGradient(
            colors: [
              AureaColors.goldCore.withValues(alpha: 0.24),
              AureaColors.goldCore.withValues(alpha: 0),
            ],
          ).createShader(Rect.fromCircle(center: center, radius: radius * 1.7)),
      );
    }

    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = glow
          ? AureaColors.goldBright
          : AureaColors.goldCore.withValues(alpha: 0.75);

    switch (variant % _variantCount) {
      case 0:
        _drawRings(canvas, center, radius, line);
      case 1:
        _drawPolygons(canvas, center, radius, line);
      case 2:
        _drawRays(canvas, center, radius, line);
      case 3:
        _drawGrid(canvas, center, radius, line);
      default:
        _drawOrbit(canvas, center, radius, line);
    }
  }

  void _drawRings(Canvas c, Offset o, double r, Paint p) {
    for (var i = 1; i <= 4; i++) {
      c.drawCircle(o, r * i / 4, p);
    }
  }

  void _drawPolygons(Canvas c, Offset o, double r, Paint p) {
    for (final sides in [3, 4, 6]) {
      final path = Path();
      for (var i = 0; i <= sides; i++) {
        final a = (i / sides) * math.pi * 2 - math.pi / 2;
        final point = o + Offset(math.cos(a) * r * sides / 6, math.sin(a) * r * sides / 6);
        if (i == 0) {
          path.moveTo(point.dx, point.dy);
        } else {
          path.lineTo(point.dx, point.dy);
        }
      }
      c.drawPath(path, p);
    }
  }

  void _drawRays(Canvas c, Offset o, double r, Paint p) {
    for (var i = 0; i < 16; i++) {
      final a = (i / 16) * math.pi * 2;
      c.drawLine(
        o + Offset(math.cos(a) * r * 0.35, math.sin(a) * r * 0.35),
        o + Offset(math.cos(a) * r, math.sin(a) * r),
        p,
      );
    }
    c.drawCircle(o, r * 0.35, p);
  }

  void _drawGrid(Canvas c, Offset o, double r, Paint p) {
    for (var i = -2; i <= 2; i++) {
      final d = r * i / 2;
      c.drawLine(
        o + Offset(d, -r),
        o + Offset(d, r),
        p,
      );
      c.drawLine(
        o + Offset(-r, d),
        o + Offset(r, d),
        p,
      );
    }
    c.drawCircle(o, r, p);
  }

  void _drawOrbit(Canvas c, Offset o, double r, Paint p) {
    c.drawCircle(o, r * 0.35, p);
    c.save();
    c.translate(o.dx, o.dy);
    c.rotate(0.4);
    c.drawOval(
      Rect.fromCenter(center: Offset.zero, width: r * 2, height: r * 0.8),
      p,
    );
    c.rotate(1.2);
    c.drawOval(
      Rect.fromCenter(center: Offset.zero, width: r * 2, height: r * 0.8),
      p,
    );
    c.restore();
  }

  @override
  bool shouldRepaint(covariant _ObjectPainter old) =>
      old.objectId != objectId || old.variant != variant || old.glow != glow;
}
