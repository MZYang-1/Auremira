import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

import '../object_stage_controller.dart';
import '../object_state.dart';

/// 开发期使用的假舞台。
///
/// M0 定案前用它跑通业务全流程；两条轨定案后由真实实现替换，
/// 业务代码只依赖 [ObjectStageController] 契约，不受影响。
///
/// 记录调用顺序（[calls]）供单测断言状态机行为。
class FakeObjectStageController extends ObjectStageController {
  FakeObjectStageController({
    String objectId = 'ember',
    int seed = 0,
  }) : _state = ObjectState(
         phase: ObjectPhase.dormant,
         charge: 0,
         objectId: objectId,
         seed: seed,
       );

  ObjectState _state;

  /// 供单测断言的调用日志
  final List<String> calls = <String>[];

  @override
  ObjectState get state => _state;

  void _set(ObjectState next, String call) {
    calls.add(call);
    _state = next;
    notifyListeners();
  }

  @override
  Future<void> setObject(String objectId, {required int seed}) async {
    _set(_state.copyWith(objectId: objectId, seed: seed), 'setObject($objectId)');
  }

  @override
  void beginCharge() {
    _set(
      _state.copyWith(phase: ObjectPhase.charging, charge: 0),
      'beginCharge',
    );
  }

  @override
  void updateCharge(double value) {
    // 高频调用：不记入 calls 日志，避免淹没断言
    _state = _state.copyWith(
      phase: ObjectPhase.charging,
      charge: value.clamp(0.0, 1.0),
    );
    notifyListeners();
  }

  @override
  Future<void> completeCharge() async {
    _set(
      _state.copyWith(phase: ObjectPhase.lit, charge: 1),
      'completeCharge',
    );
  }

  @override
  Future<void> cancelCharge() async {
    _set(
      _state.copyWith(phase: ObjectPhase.dormant, charge: 0),
      'cancelCharge',
    );
  }

  @override
  Future<void> playBloom() async {
    _set(_state.copyWith(phase: ObjectPhase.blooming), 'playBloom');
    await Future<void>.delayed(const Duration(milliseconds: 300));
    _set(_state.copyWith(phase: ObjectPhase.revealed), 'revealed');
  }

  @override
  Future<void> reset() async {
    _set(
      _state.copyWith(phase: ObjectPhase.dormant, charge: 0),
      'reset',
    );
  }

  @override
  Future<Uint8List> captureSnapshot({
    int width = 2160,
    int height = 3840,
  }) async {
    calls.add('captureSnapshot($width x $height)');
    // 假舞台：画一张纯色渐变图，尺寸正确即可，用于验证分享合成链路
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    final paint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFF0B0B0E), Color(0xFF030304)],
      ).createShader(Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()));
    canvas.drawRect(
      Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
      paint,
    );
    final picture = recorder.endRecording();
    final image = await picture.toImage(width, height);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    picture.dispose();
    image.dispose();
    return data!.buffer.asUint8List();
  }

  @override
  void pause() => calls.add('pause');

  @override
  void resume() => calls.add('resume');

  @override
  void setRenderTier(RenderTier tier) {
    _set(_state.copyWith(tier: tier), 'setRenderTier(${tier.name})');
  }

  @override
  void setReduceMotion(bool value) {
    _set(_state.copyWith(reduceMotion: value), 'setReduceMotion($value)');
  }
}
