import 'dart:async';

import 'package:aurea/platform/device.dart';
import 'package:aurea/stage/object_state.dart';
import 'package:flutter_test/flutter_test.dart';

/// 设备分级与迟滞（前端详细设计 §13.1）。
class _FakeProbe implements DeviceProbe {
  _FakeProbe(this.initial);

  final DeviceInfo initial;
  final StreamController<DeviceInfo> controller =
      StreamController<DeviceInfo>.broadcast();

  @override
  Future<DeviceInfo> info() async => initial;

  @override
  Stream<DeviceInfo> changes() => controller.stream;

  @override
  Future<void> dispose() async {
    if (!controller.isClosed) await controller.close();
  }
}

DeviceInfo info({
  RenderTier baseTier = RenderTier.high,
  bool lowPowerMode = false,
  ThermalState thermal = ThermalState.nominal,
}) => DeviceInfo(
  modelId: 'iPhone13,2',
  baseTier: baseTier,
  lowPowerMode: lowPowerMode,
  thermal: thermal,
);

void main() {
  group('targetTier 档位判定', () {
    test('high + nominal 保持 high', () {
      expect(info().targetTier, RenderTier.high);
    });

    test('低电量模式降一档', () {
      expect(info(lowPowerMode: true).targetTier, RenderTier.medium);
    });

    test('热状态 serious 降一档', () {
      expect(info(thermal: ThermalState.serious).targetTier, RenderTier.medium);
    });

    test('热状态 critical 直接降到 low', () {
      expect(info(thermal: ThermalState.critical).targetTier, RenderTier.low);
      expect(
        info(baseTier: RenderTier.medium, thermal: ThermalState.critical)
            .targetTier,
        RenderTier.low,
      );
    });

    test('低电量 + serious 叠加降两档', () {
      expect(
        info(lowPowerMode: true, thermal: ThermalState.serious).targetTier,
        RenderTier.low,
      );
    });

    test('fair 不降档', () {
      expect(info(thermal: ThermalState.fair).targetTier, RenderTier.high);
    });

    test('低档机型不会升档', () {
      expect(
        info(baseTier: RenderTier.low, thermal: ThermalState.nominal).targetTier,
        RenderTier.low,
      );
    });
  });

  group('DeviceMonitor 迟滞', () {
    test('初始档位取自探测结果', () async {
      final probe = _FakeProbe(info(baseTier: RenderTier.medium));
      final monitor = DeviceMonitor(probe);
      await monitor.start();
      expect(monitor.tier, RenderTier.medium);
      await monitor.dispose();
    });

    test('热状态 serious 立即降档', () async {
      final probe = _FakeProbe(info());
      final monitor = DeviceMonitor(
        probe,
        upgradeDelay: const Duration(milliseconds: 60),
      );
      await monitor.start();
      final events = <RenderTier>[];
      monitor.onTierChanged.listen(events.add);

      probe.controller.add(info(thermal: ThermalState.serious));
      await pumpEventQueue();
      expect(monitor.tier, RenderTier.medium);
      expect(events, [RenderTier.medium]);
      await monitor.dispose();
    });

    test('回到 nominal 后必须稳定一段时间才升回', () async {
      final probe = _FakeProbe(info());
      final monitor = DeviceMonitor(
        probe,
        upgradeDelay: const Duration(milliseconds: 80),
      );
      await monitor.start();

      probe.controller.add(info(thermal: ThermalState.serious));
      await pumpEventQueue();
      expect(monitor.tier, RenderTier.medium);

      probe.controller.add(info(thermal: ThermalState.nominal));
      await pumpEventQueue();
      // 还没到时间，不升档
      expect(monitor.tier, RenderTier.medium);

      await Future<void>.delayed(const Duration(milliseconds: 150));
      expect(monitor.tier, RenderTier.high);
      await monitor.dispose();
    });

    test('等待升档期间再次变热，取消升档', () async {
      final probe = _FakeProbe(info());
      final monitor = DeviceMonitor(
        probe,
        upgradeDelay: const Duration(milliseconds: 80),
      );
      await monitor.start();

      probe.controller.add(info(thermal: ThermalState.serious));
      await pumpEventQueue();
      probe.controller.add(info(thermal: ThermalState.nominal));
      await pumpEventQueue();
      // 定时器已启动，此时又热回来
      probe.controller.add(info(thermal: ThermalState.critical));
      await pumpEventQueue();
      expect(monitor.tier, RenderTier.low);

      await Future<void>.delayed(const Duration(milliseconds: 150));
      // 定时器被取消，不应升回
      expect(monitor.tier, RenderTier.low);
      await monitor.dispose();
    });

    test('低电量降档后恢复是即时的（无迟滞）', () async {
      final probe = _FakeProbe(info());
      final monitor = DeviceMonitor(
        probe,
        upgradeDelay: const Duration(seconds: 30),
      );
      await monitor.start();

      probe.controller.add(info(lowPowerMode: true));
      await pumpEventQueue();
      expect(monitor.tier, RenderTier.medium);

      probe.controller.add(info());
      await pumpEventQueue();
      expect(monitor.tier, RenderTier.high);
      await monitor.dispose();
    });

    test('原生通道不可用时不做动态降级', () async {
      final probe = _FakeProbe(DeviceInfo.unknown);
      final monitor = DeviceMonitor(probe);
      await monitor.start();
      expect(monitor.tier, RenderTier.high);
      expect(monitor.raw.isNative, isFalse);
      await monitor.dispose();
    });
  });
}
