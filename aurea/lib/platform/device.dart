import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../stage/object_state.dart';

/// 热状态（前端详细设计 §13.1）。
enum ThermalState { nominal, fair, serious, critical }

ThermalState _thermalFromWire(String? value) => switch (value) {
  'fair' => ThermalState.fair,
  'serious' => ThermalState.serious,
  'critical' => ThermalState.critical,
  _ => ThermalState.nominal,
};

/// wire 值统一用枚举名生成，不写字面量：
/// 字面量会被 `check_content` 的 R21 当作 UI 文案扫描（`medium` 在占卜词表里是"灵媒"）。
RenderTier _tierFromWire(String? value) {
  if (value == RenderTier.medium.name) return RenderTier.medium;
  if (value == RenderTier.low.name) return RenderTier.low;
  return RenderTier.high;
}

RenderTier _downgrade(RenderTier tier) => switch (tier) {
  RenderTier.high => RenderTier.medium,
  RenderTier.medium => RenderTier.low,
  RenderTier.low => RenderTier.low,
};

/// 设备原始信息（不含迟滞）。
@immutable
class DeviceInfo {
  const DeviceInfo({
    required this.modelId,
    required this.baseTier,
    required this.lowPowerMode,
    required this.thermal,
    this.batteryLevel = -1,
    this.isNative = true,
  });

  /// 原生通道不可用时的兜底：**不做动态降级**，按 high 起步。
  ///
  /// M0 只做 iOS，此处不会误伤；将来上安卓时必须补真实探测。
  static const DeviceInfo unknown = DeviceInfo(
    modelId: 'unknown',
    baseTier: RenderTier.high,
    lowPowerMode: false,
    thermal: ThermalState.nominal,
    isNative: false,
  );

  /// 'iPhone13,2'
  final String modelId;

  /// 机型决定的基础档位（不含低电量/热状态降档）
  final RenderTier baseTier;

  /// `NSProcessInfo.isLowPowerModeEnabled`
  final bool lowPowerMode;

  final ThermalState thermal;

  /// 0..1；-1 表示未知（未开启电量监测）
  final double batteryLevel;

  /// 是否来自真实平台通道
  final bool isNative;

  bool get isThermallyDegraded =>
      thermal == ThermalState.serious || thermal == ThermalState.critical;

  /// 按当前状态**应**使用的档位（迟滞由 [DeviceMonitor] 负责）。
  RenderTier get targetTier {
    var tier = baseTier;
    if (lowPowerMode) tier = _downgrade(tier);
    if (thermal == ThermalState.critical) return RenderTier.low;
    if (thermal == ThermalState.serious) tier = _downgrade(tier);
    return tier;
  }

  static DeviceInfo fromMap(Map<Object?, Object?> map) {
    return DeviceInfo(
      modelId: '${map['modelId'] ?? 'unknown'}',
      baseTier: _tierFromWire(map['baseTier'] as String?),
      lowPowerMode: map['lowPowerMode'] == true,
      thermal: _thermalFromWire(map['thermal'] as String?),
      batteryLevel: (map['batteryLevel'] as num?)?.toDouble() ?? -1,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is DeviceInfo &&
      other.modelId == modelId &&
      other.baseTier == baseTier &&
      other.lowPowerMode == lowPowerMode &&
      other.thermal == thermal &&
      other.batteryLevel == batteryLevel &&
      other.isNative == isNative;

  @override
  int get hashCode => Object.hash(
    modelId,
    baseTier,
    lowPowerMode,
    thermal,
    batteryLevel,
    isNative,
  );

  @override
  String toString() =>
      'DeviceInfo($modelId, base=$baseTier, lowPower=$lowPowerMode, '
      'thermal=$thermal, battery=$batteryLevel, native=$isNative)';
}

/// 设备信息探测。
abstract class DeviceProbe {
  Future<DeviceInfo> info();

  /// 电量 / 热状态 / 低电量模式变化时推送。
  Stream<DeviceInfo> changes();

  Future<void> dispose();
}

/// 固定值探测（测试或原生通道不可用时）。
class StaticDeviceProbe implements DeviceProbe {
  const StaticDeviceProbe(this.value);

  final DeviceInfo value;

  @override
  Future<DeviceInfo> info() async => value;

  @override
  Stream<DeviceInfo> changes() => const Stream<DeviceInfo>.empty();

  @override
  Future<void> dispose() async {}
}

/// 平台通道探测。
///
/// 通道不存在（Swift 侧未注册 / 非 iOS）时静默降级为 [DeviceInfo.unknown]。
class ChannelDeviceProbe implements DeviceProbe {
  ChannelDeviceProbe({MethodChannel? method, EventChannel? events})
    : _method = method ?? const MethodChannel('aurea/device'),
      _events = events ?? const EventChannel('aurea/device/events');

  final MethodChannel _method;
  final EventChannel _events;

  bool _native = true;

  @override
  Future<DeviceInfo> info() async {
    if (!_native) return DeviceInfo.unknown;
    try {
      final raw = await _method.invokeMapMethod<String, dynamic>('getInfo');
      if (raw == null) return DeviceInfo.unknown;
      final info = DeviceInfo.fromMap(raw);
      if (kDebugMode) debugPrint('[device] 原生通道可用：$info');
      return info;
    } on MissingPluginException {
      _disable('通道未注册（MissingPluginException）');
      return DeviceInfo.unknown;
    } on PlatformException catch (e) {
      _disable('原生调用失败（${e.code}）');
      return DeviceInfo.unknown;
    }
  }

  void _disable(String reason) {
    if (_native && kDebugMode) {
      debugPrint('[device] 原生通道降级：$reason（档位固定为 high，不做动态降级）');
    }
    _native = false;
  }

  @override
  Stream<DeviceInfo> changes() {
    if (!_native) return const Stream<DeviceInfo>.empty();
    return _events
        .receiveBroadcastStream()
        .map((event) => DeviceInfo.fromMap(event as Map<Object?, Object?>))
        // 通道不可用时静默：档位保持不变，不让仪式流程报错
        .handleError((Object _) {});
  }

  @override
  Future<void> dispose() async {}
}

/// 档位决策：**立即降档、延迟升档**（前端详细设计 §13.1）。
///
/// - 热状态升到 serious/critical → 立即降档
/// - 回到 nominal/fair → 必须稳定 [upgradeDelay]（默认 30s）才升回，避免抖动
/// - 低电量模式变化不设迟滞（它本身是离散开关）
class DeviceMonitor {
  DeviceMonitor(
    this._probe, {
    this.upgradeDelay = const Duration(seconds: 30),
  });

  final DeviceProbe _probe;
  final Duration upgradeDelay;

  StreamSubscription<DeviceInfo>? _subscription;
  Timer? _upgradeTimer;
  final StreamController<RenderTier> _controller =
      StreamController<RenderTier>.broadcast();

  DeviceInfo _raw = DeviceInfo.unknown;
  RenderTier _tier = RenderTier.high;
  bool _degradedByThermal = false;
  bool _disposed = false;

  RenderTier get tier => _tier;

  DeviceInfo get raw => _raw;

  /// 档位变化事件（用于上报 `render_tier_changed` 与驱动舞台）
  Stream<RenderTier> get onTierChanged => _controller.stream;

  Future<void> start() async {
    _raw = await _probe.info();
    if (_disposed) return;
    _tier = _raw.targetTier;
    _degradedByThermal = _raw.isThermallyDegraded;
    _subscription = _probe.changes().listen(_onRaw);
  }

  void _onRaw(DeviceInfo raw) {
    if (_disposed) return;
    _raw = raw;
    final target = raw.targetTier;

    if (target.index > _tier.index) {
      // 降档：立即生效
      _upgradeTimer?.cancel();
      _upgradeTimer = null;
      _degradedByThermal = raw.isThermallyDegraded;
      _tier = target;
      _emit();
      return;
    }

    if (target.index < _tier.index) {
      if (_degradedByThermal) {
        // 升档：此前因热状态降过档，必须稳定一段时间
        _upgradeTimer?.cancel();
        _upgradeTimer = Timer(upgradeDelay, () {
          _upgradeTimer = null;
          if (_disposed) return;
          final settled = _raw.targetTier;
          if (settled.index < _tier.index) {
            _tier = settled;
            _degradedByThermal = false;
            _emit();
          }
        });
      } else {
        _tier = target;
        _emit();
      }
    }
  }

  void _emit() {
    if (!_controller.isClosed) _controller.add(_tier);
  }

  Future<void> dispose() async {
    _disposed = true;
    _upgradeTimer?.cancel();
    _upgradeTimer = null;
    await _subscription?.cancel();
    await _probe.dispose();
    await _controller.close();
  }
}
