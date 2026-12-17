/// 阅读闸门（前端详细设计 §9 S6）。
///
/// "阅读完成后（全部显示 + 至少停留 3s）才允许 `Keep it`" —— 这条规则放在领域层，
/// 不让 UI 各自实现：UI 只负责"所有行已浮现"时上报，**最短停留由状态机强制**。
/// 这样即使动画被点击加速跳过，3 秒的最低阅读时间也不会被绕过。
class ReadingGate {
  const ReadingGate._();

  /// 最短停留时长。设计规范未给数值，按"30 秒仪式"的节奏取 3 秒。
  static const Duration minDwell = Duration(seconds: 3);

  /// 距离满足最短停留还差多久（已满足返回 [Duration.zero]）。
  ///
  /// [minDwell] 可注入，生产固定 [ReadingGate.minDwell]，测试覆盖为极短时长。
  static Duration remaining({
    required int startedAtMs,
    required int nowMs,
    Duration minDwell = ReadingGate.minDwell,
  }) {
    final elapsed = nowMs - startedAtMs;
    final need = minDwell.inMilliseconds;
    if (elapsed >= need) return Duration.zero;
    return Duration(milliseconds: need - (elapsed < 0 ? 0 : elapsed));
  }

  static bool canComplete({
    required int startedAtMs,
    required int nowMs,
    Duration minDwell = ReadingGate.minDwell,
  }) =>
      remaining(startedAtMs: startedAtMs, nowMs: nowMs, minDwell: minDwell) ==
      Duration.zero;
}
