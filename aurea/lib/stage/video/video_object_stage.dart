import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import '../../core/tokens/aurea_colors.dart';
import '../../core/tokens/aurea_space.dart';
import '../fake/fake_object_stage.dart';
import '../object_stage.dart';
import '../object_state.dart';
import 'video_object_stage_controller.dart';

/// 视频轨舞台（M0 轨 2）。
///
/// 用三条循环视频渲染灵物三态，蓄力进度环叠加在视频之上。
/// 视频不可用时（素材缺失/解码失败）自动降级到 [FakeObjectStage] 的
/// Canvas 绘制，业务与手势流程不受影响。
class VideoObjectStage extends ObjectStage {
  const VideoObjectStage({super.key, required super.controller});

  @override
  Widget build(BuildContext context) {
    final controller = this.controller;
    if (controller is! VideoObjectStageController) {
      // 依赖注入了别的控制器（如测试）→ 交回对应实现
      return FakeObjectStage(controller: controller);
    }
    return _VideoStageBody(controller: controller);
  }
}

class _VideoStageBody extends StatefulWidget {
  const _VideoStageBody({required this.controller});

  final VideoObjectStageController controller;

  @override
  State<_VideoStageBody> createState() => _VideoStageBodyState();
}

class _VideoStageBodyState extends State<_VideoStageBody> {
  @override
  void initState() {
    super.initState();
    // 首帧可能 VideoPlayerController 尚未就绪，监听控制器变化即可重建。
    widget.controller.addListener(_onControllerChanged);
  }

  @override
  void didUpdateWidget(covariant _VideoStageBody oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_onControllerChanged);
      widget.controller.addListener(_onControllerChanged);
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onControllerChanged);
    super.dispose();
  }

  void _onControllerChanged() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = widget.controller;
    if (!ctrl.videoReady || ctrl.activePlayer == null) {
      // 视频不可用：Canvas 金线圈兜底
      return FakeObjectStage(controller: ctrl);
    }

    final player = ctrl.activePlayer!;
    final state = ctrl.state;

    return Stack(
      fit: StackFit.expand,
      children: [
        // 视频铺满，保留原始 1080×1920 比例裁剪居中
        Center(
          child: FittedBox(
            fit: BoxFit.cover,
            child: SizedBox(
              width: player.value.size.width,
              height: player.value.size.height,
              child: VideoPlayer(player),
            ),
          ),
        ),
        // 蓄力进度环 + 阶段提示叠加（不拦截手势）
        IgnorePointer(
          child: CustomPaint(
            painter: _ChargeRingPainter(state: state),
            size: Size.infinite,
          ),
        ),
      ],
    );
  }
}

/// 蓄力进度环。仅 charging 阶段绘制，与假舞台视觉一致。
class _ChargeRingPainter extends CustomPainter {
  const _ChargeRingPainter({required this.state});

  final ObjectState state;

  @override
  void paint(Canvas canvas, Size size) {
    if (state.phase != ObjectPhase.charging || state.charge <= 0) return;
    final center = Offset(
      size.width / 2,
      size.height * AureaSpace.objectCenterRatio,
    );
    final radius = math.min(size.width, size.height) * 0.16 * 1.45;
    final ringRect = Rect.fromCircle(center: center, radius: radius);

    canvas.drawCircle(
      center,
      radius,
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

  @override
  bool shouldRepaint(covariant _ChargeRingPainter old) => old.state != state;
}
