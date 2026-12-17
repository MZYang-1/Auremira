import 'dart:async';

import 'package:aurea/platform/haptics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// 触觉通道的降级语义（前端详细设计 §11.1）。
///
/// 关键区别：**永久不可用**（通道不存在 / 设备不支持）才关掉原生通道，
/// **临时失败**（引擎被系统打断）只降级这一次。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('aurea/haptics_test');
  late List<MethodCall> nativeCalls;
  late List<String> fallbackCalls;
  late Object? Function(MethodCall call) responder;

  setUp(() {
    nativeCalls = [];
    fallbackCalls = [];
    responder = (_) => null;

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          nativeCalls.add(call);
          final result = responder(call);
          if (result is PlatformException) throw result;
          if (result is MissingPluginException) throw result;
          return result;
        });

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          fallbackCalls.add(call.method);
          return null;
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null);
  });

  test('原生通道可用时全部转发，不走降级', () async {
    final haptics = ChannelHaptics(channel: channel);

    await haptics.startRamp();
    await haptics.updateIntensity(0.5);
    await haptics.stop();
    await haptics.impact(AureaImpact.heavy);
    await haptics.transient(intensity: 0.8, sharpness: 0.3);

    expect(
      nativeCalls.map((c) => c.method),
      ['startRamp', 'updateIntensity', 'stop', 'impact', 'transient'],
    );
    expect(nativeCalls[1].arguments, {'value': 0.5});
    expect(nativeCalls[3].arguments, {'kind': 'heavy'});
    expect(fallbackCalls, isEmpty);
  });

  test('设备不支持（UNAVAILABLE）→ 永久降级，不再尝试原生通道', () async {
    responder = (_) => PlatformException(
      code: 'UNAVAILABLE',
      message: '设备不支持 Core Haptics',
    );
    final haptics = ChannelHaptics(channel: channel);

    await haptics.startRamp();
    await haptics.updateIntensity(0.3);
    await haptics.stop();
    await haptics.impact(AureaImpact.light);

    // 只有第一次 startRamp 打到原生
    expect(nativeCalls.map((c) => c.method), ['startRamp']);
    // 之后走 Flutter 离散档位
    expect(fallbackCalls, isNotEmpty);
  });

  test('临时失败（HAPTICS_ERROR）→ 只降级这一次，下次仍走原生', () async {
    var failNext = true;
    responder = (call) {
      if (failNext && call.method == 'startRamp') {
        failNext = false;
        return PlatformException(code: 'HAPTICS_ERROR', message: '引擎被打断');
      }
      return null;
    };
    final haptics = ChannelHaptics(channel: channel);

    await haptics.startRamp(); // 失败
    await haptics.startRamp(); // 应再次尝试原生

    expect(nativeCalls.map((c) => c.method), ['startRamp', 'startRamp']);
  });

  test('通道不存在（MissingPluginException）→ 永久降级', () async {
    responder = (_) => MissingPluginException('no implementation');
    final haptics = ChannelHaptics(channel: channel);

    await haptics.startRamp();
    await haptics.updateIntensity(0.6);
    await haptics.stop();

    expect(nativeCalls.map((c) => c.method), ['startRamp']);
    expect(fallbackCalls, isNotEmpty);
  });

  test('updateIntensity 中途临时失败后，stop 仍会通知原生（防止一直震）', () async {
    var failing = false;
    responder = (call) {
      if (failing && call.method == 'updateIntensity') {
        return PlatformException(code: 'HAPTICS_ERROR', message: '中断');
      }
      return null;
    };
    final haptics = ChannelHaptics(channel: channel);

    await haptics.startRamp();
    failing = true;
    await haptics.updateIntensity(0.9);
    await haptics.stop();

    expect(nativeCalls.map((c) => c.method), [
      'startRamp',
      'updateIntensity',
      'stop',
    ]);
  });

  test('原生不返回时超时降级，不会把调用方永久挂起', () async {
    // 模拟"通道实例被释放"：handler 永不回 result
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) {
          nativeCalls.add(call);
          return Completer<void>().future; // 永不完成
        });

    final haptics = ChannelHaptics(
      channel: channel,
      timeout: const Duration(milliseconds: 30),
    );

    // 关键：这些 await 必须返回，否则仪式状态机会卡死
    await haptics.startRamp();
    await haptics.updateIntensity(0.5);
    await haptics.stop();
    await haptics.impact(AureaImpact.heavy);
    await haptics.transient();

    // 超时属临时失败：仍保留原生通道，下次仍会尝试。
    // startRamp 超时 → 本地标记未在蓄力，updateIntensity 走离散降级（不再打原生）
    expect(nativeCalls.map((c) => c.method), [
      'startRamp',
      'stop',
      'impact',
      'transient',
    ]);
    expect(fallbackCalls, isNotEmpty);
  });
}
