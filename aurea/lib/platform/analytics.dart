import 'package:flutter/foundation.dart';

/// 埋点抽象（前端详细设计 §17）。
///
/// M2 接入 TelemetryDeck（App ID 由 `--dart-define` 注入，不进代码库）。
/// 当前 P0 用 [NoopAnalytics] 只做结构化日志，测试用 [RecordingAnalytics]
/// 断言事件与属性。features 层只依赖本契约，不直接依赖任何 SDK。
///
/// 硬规则（§17 / 产品承诺）：
/// - **绝不上报**：生日、灵物名字、完整日期、设备名、IP。
/// - A/B 聚合键必须是 `copy_id + copy_revision + content_version`，
///   只按 `copy_id` 聚合会把改写前后的数据混在一起。
abstract class AureaAnalytics {
  void track(String event, {Map<String, Object?> properties = const {}});
}

class NoopAnalytics implements AureaAnalytics {
  const NoopAnalytics();

  @override
  void track(String event, {Map<String, Object?> properties = const {}}) {
    if (kDebugMode) {
      debugPrint('[analytics] $event $properties');
    }
  }
}

/// 记录型埋点，仅用于测试断言。
class RecordingAnalytics implements AureaAnalytics {
  final List<({String event, Map<String, Object?> properties})> events = [];

  @override
  void track(String event, {Map<String, Object?> properties = const {}}) {
    events.add((event: event, properties: Map.unmodifiable(properties)));
  }
}
