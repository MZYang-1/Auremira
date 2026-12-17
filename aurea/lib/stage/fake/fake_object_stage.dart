import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/tokens/aurea_colors.dart';
import '../../core/tokens/aurea_space.dart';
import '../object_stage.dart';
import '../object_stage_controller.dart';
import '../object_state.dart';

/// 假舞台的视觉实现。
///
/// 只是**开发期占位**，用来跑通蓄力 → 点亮 → 绽放 → 揭晓的业务流程与分享合成链路。
/// 真正的视觉表现由 M0 双轨验证决定，这里不承担"炫酷"的责任。
class FakeObjectStage extends ObjectStage {
  const FakeObjectStage({super.key, required super.controller});

  @override
  Widget build(BuildContext context) {
    return _FakeStageBody(controller: controller);
  }
}

class _FakeStageBody extends StatefulWidget {
  const _FakeStageBody({required this.controller});

  final ObjectStageController controller;

  @override
  State<_FakeStageBody> createState() => _FakeStageBodyState();
}

class _FakeStageBodyState extends State<_FakeStageBody>
    with SingleTickerProviderStateMixin {
  late final AnimationController _breath;

  @override
  void initState() {
    super.initState();
    _breath = AnimationController(
      vsync: this,
      duration: AureaMotion.breathCycle,
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _breath.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([widget.controller, _breath]),
      builder: (context, _) {
        final state = widget.controller.state;
        return CustomPaint(
          painter: _FakeStagePainter(
            state: state,
            breath: state.reduceMotion ? 0.5 : _breath.value,
          ),
          size: Size.infinite,
        );
      },
    );
  }
}

class _FakeStagePainter extends CustomPainter {
  _FakeStagePainter({required this.state, required this.breath});

  final ObjectState state;

  /// 0..1 呼吸相位
  final double breath;

  /// 灵物变体 → 色调（设计规范 §2.2 金色三档 + 少量偏移）
  Color get _tint {
    final variant = state.seed % 5;
    return switch (variant) {
      0 => AureaColors.goldCore,
      1 => AureaColors.goldBright,
      2 => const Color(0xFFE0B48A),
      3 => const Color(0xFFD9C08A),
      _ => const Color(0xFFC9A46C),
    };
  }

  /// 光强：休眠 0.25–0.35 呼吸，蓄力线性拉满，点亮后稳定
  double get _intensity {
    switch (state.phase) {
      case ObjectPhase.dormant:
        return 0.25 + 0.10 * breath;
      case ObjectPhase.charging:
        return 0.35 + 0.65 * state.charge;
      case ObjectPhase.lit:
      case ObjectPhase.revealed:
        return 1.0;
      case ObjectPhase.blooming:
        return 1.35;
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(
      size.width / 2,
      size.height * AureaSpace.objectCenterRatio,
    );
    final radius = math.min(size.width, size.height) * 0.16;
    final tint = _tint;
    final intensity = _intensity;

    // 外层光晕
    final haloPaint = Paint()
      ..shader = RadialGradient(
        colors: [
          tint.withValues(alpha: (0.55 * intensity).clamp(0.0, 1.0)),
          tint.withValues(alpha: 0),
        ],
      ).createShader(Rect.fromCircle(center: center, radius: radius * 3.2));
    canvas.drawCircle(center, radius * 3.2, haloPaint);

    // 灵物本体
    final bodyPaint = Paint()
      ..shader = RadialGradient(
        colors: [
          Color.lerp(AureaColors.bgVoid, tint, (0.25 + 0.6 * intensity).clamp(0.0, 1.0))!,
          Color.lerp(AureaColors.bgVoid, tint, (0.08 + 0.25 * intensity).clamp(0.0, 1.0))!,
        ],
      ).createShader(Rect.fromCircle(center: center, radius: radius));
    canvas.drawCircle(center, radius, bodyPaint);

    // 细金线描边
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = tint.withValues(alpha: (0.25 + 0.5 * intensity).clamp(0.0, 1.0)),
    );

    // 蓄力进度环
    if (state.phase == ObjectPhase.charging && state.charge > 0) {
      final ringRect = Rect.fromCircle(center: center, radius: radius * 1.45);
      canvas.drawCircle(
        center,
        radius * 1.45,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = AureaColors.goldDeep.withValues(alpha: 0.4),
      );
      canvas.drawArc(
        ringRect,
        -math.pi / 2,
        2 * math.pi * state.charge,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..strokeCap = StrokeCap.round
          ..color = AureaColors.goldBright,
      );
    }

    // 牌面**不在舞台里画**：揭晓后的牌由 UI 层（features/reading）渲染，
    // 这样两条轨（真 3D / 视频）都不需要各自实现牌面，也不会出现两层牌重叠。
    // 若将来真 3D 轨要让牌从灵物内部"浮现"，需先在舞台契约里加显式开关，
    // 而不是让舞台默默画一份。
  }

  @override
  bool shouldRepaint(covariant _FakeStagePainter oldDelegate) =>
      oldDelegate.state != state || oldDelegate.breath != breath;
}
