import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:flutter/services.dart';
import 'package:video_player/video_player.dart';

import '../../core/tokens/aurea_space.dart';
import '../object_stage_controller.dart';
import '../object_state.dart';

/// 视频轨舞台控制器（M0 轨 2）。
///
/// 三条循环视频对应灵物三态：
/// - `dormant` → `{objectId}_dormant.mp4`（休眠，循环）
/// - `lit`     → `{objectId}_lit.mp4`（点亮，循环）
/// - `bloom`   → `{objectId}_bloom.mp4`（绽放，单次）
///
/// `charging` 复用 dormant 视频，发光/进度由视图层的叠加环承担；
/// `revealed` 复用 lit 视频（牌由 UI 层单独渲染，舞台不画牌）。
///
/// 业务代码只依赖 [ObjectStageController] 契约，与假舞台签名完全一致。
///
/// 降级：任一视频初始化失败（素材缺失/解码不支持）→ [videoReady] 为 false，
/// 视图改用假舞台的 Canvas 绘制，业务流程不中断。
class VideoObjectStageController extends ObjectStageController {
  VideoObjectStageController();

  ObjectState _state = const ObjectState(
    phase: ObjectPhase.dormant,
    charge: 0,
    objectId: 'ember',
    seed: 0,
  );

  @override
  ObjectState get state => _state;

  final Map<String, VideoPlayerController> _players = {};
  VideoPlayerController? _active;
  String? _activeAssetKey;

  /// 当前激活的视频播放器（供 [VideoObjectStage] 挂载），可能为 null。
  VideoPlayerController? get activePlayer => _active;

  /// 视频是否可用。false 时视图降级到假舞台绘制。
  bool get videoReady => _videoReady;
  bool _videoReady = false;

  /// 异步初始化的代次，防止旧 objectId 的初始化结果覆盖新状态。
  int _initGeneration = 0;
  bool _disposed = false;

  void _setState(ObjectState next) {
    _state = next;
    if (!_disposed) notifyListeners();
  }

  // ---- 视频资源管理 ----

  static const List<String> _phaseAssets = <String>['dormant', 'lit', 'bloom'];

  String _assetPath(String objectId, String key) =>
      'assets/video/${objectId}_$key.mp4';

  /// 加载并初始化三条视频。失败时不抛错，标记降级。
  Future<void> _initVideos(String objectId) async {
    final generation = ++_initGeneration;
    await _disposePlayers();
    if (_disposed || generation != _initGeneration) return;

    final loaded = <String, VideoPlayerController>{};
    try {
      for (final key in _phaseAssets) {
        final controller = VideoPlayerController.asset(_assetPath(objectId, key));
        await controller.initialize();
        if (_disposed || generation != _initGeneration) {
          await controller.dispose();
          return;
        }
        controller.setLooping(key != 'bloom');
        loaded[key] = controller;
      }
      _players.addAll(loaded);
      _videoReady = true;
      if (kDebugMode) {
        debugPrint('[stage] 视频轨就绪：$objectId（3 条循环）');
      }
    } catch (e) {
      for (final controller in loaded.values) {
        await controller.dispose();
      }
      loaded.clear();
      _videoReady = false;
      if (kDebugMode) {
        debugPrint('[stage] 视频轨不可用，降级假舞台：$e');
      }
    }
    if (!_disposed) notifyListeners();
    if (_videoReady) await _applyPhase();
  }

  Future<void> _disposePlayers() async {
    _active = null;
    _activeAssetKey = null;
    final players = _players.values.toList();
    _players.clear();
    for (final controller in players) {
      await controller.dispose();
    }
  }

  /// phase → 视频 key。charging 用 dormant，revealed 用 lit。
  String _assetKeyFor(ObjectPhase phase) => switch (phase) {
        ObjectPhase.blooming => 'bloom',
        ObjectPhase.lit || ObjectPhase.revealed => 'lit',
        _ => 'dormant',
      };

  /// 按当前 phase 切换视频；仅在目标视频变化时操作，避免 updateCharge 每帧重启。
  Future<void> _applyPhase() async {
    if (!_videoReady || _disposed) return;
    final key = _assetKeyFor(_state.phase);
    if (key == _activeAssetKey) {
      // 播放/暂停状态可能与 Reduce Motion 不同步，统一纠正一次
      _syncPlayback();
      return;
    }

    final previous = _active;
    final next = _players[key];
    if (next == null) return;

    await previous?.pause();
    if (key == 'bloom') {
      await next.seekTo(Duration.zero);
    }
    _active = next;
    _activeAssetKey = key;
    _syncPlayback();
    if (!_disposed) notifyListeners();
  }

  void _syncPlayback() {
    final player = _active;
    if (player == null) return;
    if (_state.reduceMotion) {
      if (player.value.isPlaying) player.pause();
    } else if (!player.value.isPlaying) {
      unawaited(player.play());
    }
  }

  // ---- ObjectStageController 契约 ----

  @override
  Future<void> setObject(String objectId, {required int seed}) async {
    final objectChanged = _state.objectId != objectId;
    _setState(_state.copyWith(objectId: objectId, seed: seed));
    if (objectChanged || !_videoReady) {
      await _initVideos(objectId);
    }
  }

  @override
  void beginCharge() {
    _setState(_state.copyWith(phase: ObjectPhase.charging, charge: 0));
    unawaited(_applyPhase());
  }

  @override
  void updateCharge(double value) {
    // 高频调用：只更新数值，不切换视频（_applyPhase 内部按 key 短路）
    _setState(
      _state.copyWith(
        phase: ObjectPhase.charging,
        charge: value.clamp(0.0, 1.0),
      ),
    );
  }

  @override
  Future<void> completeCharge() async {
    _setState(_state.copyWith(phase: ObjectPhase.lit, charge: 1));
    await _applyPhase();
  }

  @override
  Future<void> cancelCharge() async {
    _setState(_state.copyWith(phase: ObjectPhase.dormant, charge: 0));
    await _applyPhase();
  }

  @override
  Future<void> playBloom() async {
    _setState(_state.copyWith(phase: ObjectPhase.blooming));
    await _applyPhase();
    // 绽放块 2.4s（减弱动效时更短）；视频本身 5s，不阻塞到播完。
    final wait = _state.reduceMotion ? AureaMotion.long : AureaMotion.bloom;
    await Future<void>.delayed(wait);
    if (_disposed) return;
    _setState(_state.copyWith(phase: ObjectPhase.revealed));
    await _applyPhase();
  }

  @override
  Future<void> reset() async {
    _setState(_state.copyWith(phase: ObjectPhase.dormant, charge: 0));
    await _applyPhase();
  }

  @override
  Future<Uint8List> captureSnapshot({
    int width = 2160,
    int height = 3840,
  }) async {
    // video_player 不提供逐帧像素读取；用同款灵物的静帧 preview.webp
    // 合成一张 2160×3840 的底图，供分享卡片使用。解码失败时留纯色底。
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.drawRect(
      Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF0B0B0E), Color(0xFF030304)],
        ).createShader(Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble())),
    );

    try {
      final bytes = await rootBundle.load(
        'assets/objects/${_state.objectId}_preview.webp',
      );
      final image = await decodeImageFromList(bytes.buffer.asUint8List());
      final side = math.min(width, height) * 0.82;
      final dst = Rect.fromCenter(
        center: Offset(width / 2, height * AureaSpace.objectCenterRatio),
        width: side,
        height: side,
      );
      canvas.drawImageRect(
        image,
        Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
        dst,
        Paint(),
      );
      image.dispose();
    } catch (e) {
      if (kDebugMode) debugPrint('[stage] 截图静帧解码失败，用纯色底：$e');
    }

    final picture = recorder.endRecording();
    final image = await picture.toImage(width, height);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    picture.dispose();
    image.dispose();
    return data!.buffer.asUint8List();
  }

  @override
  void pause() {
    _active?.pause();
  }

  @override
  void resume() {
    _syncPlayback();
  }

  @override
  void setRenderTier(RenderTier tier) {
    // 视频轨素材为固定分辨率，档位只记录到 state；
    // 未来若提供高低两档素材，可在此按 tier 重新 setObject。
    _setState(_state.copyWith(tier: tier));
  }

  @override
  void setReduceMotion(bool value) {
    _setState(_state.copyWith(reduceMotion: value));
    _syncPlayback();
  }

  @override
  void dispose() {
    _disposed = true;
    _initGeneration++;
    unawaited(_disposePlayers());
    super.dispose();
  }
}
