/// 时间源抽象。所有涉及"现在"的逻辑都通过它取时间，测试可注入固定时钟。
abstract class Clock {
  const Clock();

  /// 本地时间（用户设备时区）
  DateTime now();
}

class SystemClock extends Clock {
  const SystemClock();

  @override
  DateTime now() => DateTime.now();
}

/// 测试用固定时钟。
class FixedClock extends Clock {
  FixedClock(this._now);

  DateTime _now;

  /// 推进/设定当前时间
  void setNow(DateTime value) => _now = value;

  /// 前进指定时长
  void advance(Duration delta) => _now = _now.add(delta);

  @override
  DateTime now() => _now;
}
