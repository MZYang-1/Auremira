import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// 通知权限状态（S4 用）。
enum NotificationPermission { granted, denied, undetermined }

/// 本地通知能力抽象。
///
/// P0 只在 onboarding S4 请求授权 + 设置每日一次提醒，无服务端推送。
/// 生产用 [ChannelNotifications]（Swift 侧 UNUserNotificationCenter）；
/// 测试/非 iOS 用 [NoopNotifications]。
abstract class AureaNotifications {
  Future<NotificationPermission> getPermission();

  /// 请求授权。返回用户选择的结果。
  Future<NotificationPermission> requestPermission();

  /// 设置每日本地提醒（HH:mm）。未授权时静默失败。
  Future<void> scheduleDaily({required String time, required List<String> lines});
}

class NoopNotifications implements AureaNotifications {
  const NoopNotifications({this.permission = NotificationPermission.denied});

  final NotificationPermission permission;

  @override
  Future<NotificationPermission> getPermission() async => permission;

  @override
  Future<NotificationPermission> requestPermission() async => permission;

  @override
  Future<void> scheduleDaily({
    required String time,
    required List<String> lines,
  }) async {}
}

/// 与 Swift `NotificationsChannel.swift` 对应。
///
/// 所有调用带超时：原生不回 result 时绝不阻塞 onboarding（同触觉通道的教训）。
class ChannelNotifications implements AureaNotifications {
  ChannelNotifications({MethodChannel? channel, this.timeout = const Duration(milliseconds: 500)})
    : _channel = channel ?? const MethodChannel('aurea/notifications');

  final MethodChannel _channel;
  final Duration timeout;
  bool _nativeAvailable = true;

  Future<T?> _call<T>(String method, [Object? arguments]) async {
    if (!_nativeAvailable) return null;
    try {
      return await _channel.invokeMethod<T>(method, arguments).timeout(timeout);
    } on MissingPluginException {
      _nativeAvailable = false;
      if (kDebugMode) debugPrint('[notifications] 通道未注册，禁用原生调用');
      return null;
    } on PlatformException catch (e) {
      if (kDebugMode) debugPrint('[notifications] $method 失败：${e.code}');
      return null;
    } on TimeoutException {
      if (kDebugMode) debugPrint('[notifications] $method 超时（按临时失败处理）');
      return null;
    }
  }

  @override
  Future<NotificationPermission> getPermission() async {
    final raw = await _call<String>('getPermission');
    return _fromWire(raw) ?? NotificationPermission.undetermined;
  }

  @override
  Future<NotificationPermission> requestPermission() async {
    final raw = await _call<String>('requestPermission');
    return _fromWire(raw) ?? NotificationPermission.denied;
  }

  @override
  Future<void> scheduleDaily({
    required String time,
    required List<String> lines,
  }) async {
    await _call<void>('scheduleDaily', {'time': time, 'lines': lines});
  }

  NotificationPermission? _fromWire(String? raw) {
    // wire 值用枚举名生成，不写字面量（R21 会把字面量当 UI 文案扫描）
    for (final p in NotificationPermission.values) {
      if (raw == p.name) return p;
    }
    return null;
  }
}
