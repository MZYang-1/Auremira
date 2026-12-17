import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// 触觉强度档位
enum AureaImpact { light, medium, heavy, rigid }

/// 触觉抽象（前端详细设计 §11.1）。
///
/// Flutter 自带的 `HapticFeedback` 只有离散档位，**做不出"随蓄力渐强"**，
/// 所以真机走自写 Core Haptics 通道；通道不可用时降级到离散档位。
abstract class AureaHaptics {
  /// 开始一段持续触觉（蓄力）
  Future<void> startRamp();

  /// 更新强度，0..1，蓄力期间每 16ms 调用一次
  Future<void> updateIntensity(double value);

  Future<void> stop();

  Future<void> impact(AureaImpact kind);

  /// 短促瞬态
  Future<void> transient({double intensity = 1.0, double sharpness = 0.5});
}

/// 关闭触觉或不支持时使用。
class NoopHaptics implements AureaHaptics {
  const NoopHaptics();

  @override
  Future<void> startRamp() async {}

  @override
  Future<void> updateIntensity(double value) async {}

  @override
  Future<void> stop() async {}

  @override
  Future<void> impact(AureaImpact kind) async {}

  @override
  Future<void> transient({
    double intensity = 1.0,
    double sharpness = 0.5,
  }) async {}
}

/// Core Haptics 平台通道实现。
///
/// 原生侧（Swift）未实现或调用失败时自动降级到 `HapticFeedback`，
/// 保证仪式流程不因触觉失败而中断。
///
/// **三类失败要分开对待**：
/// - `MissingPluginException` / 错误码 `UNAVAILABLE`（设备不支持 Core Haptics）
///   → **永久**降级，之后不再尝试原生通道
/// - 其他 `PlatformException`（引擎被系统打断、在后台启动失败等）
///   → **只对本次调用**降级，下次仍走原生通道
/// - 超时（原生侧没有回 result，例如通道实例被释放）
///   → 同样只对本次降级。**必须有超时**：仪式控制器里有 `await _haptics.stop()`，
///     原生不返回就会把状态机永久卡在当前阶段。
class ChannelHaptics implements AureaHaptics {
  ChannelHaptics({
    MethodChannel? channel,
    Duration timeout = const Duration(milliseconds: 250),
  }) : _channel = channel ?? const MethodChannel('aurea/haptics'),
       _timeout = timeout;

  final MethodChannel _channel;
  final Duration _timeout;

  bool _nativeAvailable = true;
  bool _rampActive = false;
  int _lastFallbackStep = 0;
  bool _confirmed = false;

  /// 调用原生通道。返回 `true` 表示原生成功，`false` 表示本次失败（已按语义处理）。
  Future<bool> _call(String method, [Map<String, Object?>? arguments]) async {
    if (!_nativeAvailable) return false;
    try {
      await _channel.invokeMethod<void>(method, arguments).timeout(_timeout);
      if (!_confirmed && kDebugMode) {
        _confirmed = true;
        debugPrint('[haptics] 原生 Core Haptics 通道可用');
      }
      return true;
    } on MissingPluginException {
      _disablePermanently('通道未注册（MissingPluginException）');
    } on PlatformException catch (e) {
      if (e.code == 'UNAVAILABLE') {
        _disablePermanently('设备不支持（${e.code}）');
      } else if (kDebugMode) {
        debugPrint('[haptics] $method 临时失败：${e.code}');
      }
    } on TimeoutException {
      if (kDebugMode) {
        debugPrint('[haptics] $method 超时（原生未返回），本次降级');
      }
    }
    return false;
  }

  /// 永久关闭原生通道（通道不存在或设备不支持）。
  void _disablePermanently(String reason) {
    if (_nativeAvailable && kDebugMode) {
      debugPrint('[haptics] 原生通道永久降级：$reason');
    }
    _nativeAvailable = false;
    _rampActive = false;
  }

  @override
  Future<void> startRamp() async {
    _lastFallbackStep = 0;
    _rampActive = await _call('startRamp');
  }

  @override
  Future<void> updateIntensity(double value) async {
    final v = value.clamp(0.0, 1.0);
    if (_nativeAvailable && _rampActive) {
      final ok = await _call('updateIntensity', {'value': v});
      if (ok) return;
      if (_nativeAvailable) {
        // 临时失败：本次降级，但保留原生通道可用性
        _rampActive = false;
        return;
      }
    }
    // 降级：每 25% 触发一次离散触觉
    final step = (v * 4).floor();
    if (step > _lastFallbackStep) {
      _lastFallbackStep = step;
      await HapticFeedback.lightImpact();
    }
  }

  @override
  Future<void> stop() async {
    _rampActive = false;
    // 即使本地认为没在蓄力也要通知原生侧：startRamp 成功但中途 updateIntensity
    // 临时失败时，原生连续事件仍在播放，不 stop 会一直震到事件自然结束。
    await _call('stop');
  }

  @override
  Future<void> impact(AureaImpact kind) async {
    if (await _call('impact', {'kind': kind.name})) return;
    if (_nativeAvailable) return; // 临时失败：只降级这一次
    switch (kind) {
      case AureaImpact.light:
        await HapticFeedback.lightImpact();
      case AureaImpact.medium:
        await HapticFeedback.mediumImpact();
      case AureaImpact.heavy:
      case AureaImpact.rigid:
        await HapticFeedback.heavyImpact();
    }
  }

  @override
  Future<void> transient({
    double intensity = 1.0,
    double sharpness = 0.5,
  }) async {
    final ok = await _call('transient', {
      'intensity': intensity.clamp(0.0, 1.0),
      'sharpness': sharpness.clamp(0.0, 1.0),
    });
    if (ok || _nativeAvailable) return; // 临时失败：只降级这一次
    await HapticFeedback.selectionClick();
  }
}
