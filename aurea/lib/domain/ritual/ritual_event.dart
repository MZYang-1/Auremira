/// 仪式事件（前端详细设计 §4.2）。
///
/// 非法迁移一律丢弃并记日志，不崩溃。
sealed class RitualEvent {
  const RitualEvent();
}

/// 用户开始长按
class PressStarted extends RitualEvent {
  const PressStarted();
}

/// 用户中途松手
class PressCancelled extends RitualEvent {
  const PressCancelled();
}

/// charge 达到 1.0
class ChargeCompleted extends RitualEvent {
  const ChargeCompleted();
}

/// 舞台回调：牌已翻转完成
class CardRevealed extends RitualEvent {
  const CardRevealed();
}

class ReadingStarted extends RitualEvent {
  const ReadingStarted();
}

class ReadingCompleted extends RitualEvent {
  const ReadingCompleted();
}

class CardKept extends RitualEvent {
  const CardKept();
}

/// 跨日重置
class DayRolledOver extends RitualEvent {
  const DayRolledOver();
}

class ObjectSwitched extends RitualEvent {
  const ObjectSwitched(this.objectId);

  final String objectId;
}
