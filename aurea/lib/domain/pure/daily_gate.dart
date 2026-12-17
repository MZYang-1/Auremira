import '../models/draw.dart';

/// 每日一次的闸门（前端详细设计 §5）。
///
/// 规则：以**用户设备本地日期**为闸门，每天最多一次。
/// 用日期字符串而非"距上次 ≥24h"，因此夏令时切换日（23/25 小时）不受影响。
abstract class DailyGate {
  /// 本地日期键 `YYYY-MM-DD`
  static String dateKey(DateTime d) {
    final y = d.year.toString().padLeft(4, '0');
    final m = d.month.toString().padLeft(2, '0');
    final day = d.day.toString().padLeft(2, '0');
    return '$y-$m-$day';
  }

  /// 今日是否可进行仪式。
  ///
  /// | 场景 | 行为 |
  /// |---|---|
  /// | 首次使用 | 允许 |
  /// | 同一天重复打开 | 拒绝（仪式已完成，展示今日牌） |
  /// | 跨过本地 0 点 | 允许 |
  /// | 时钟被回拨（today < last） | **拒绝**，防止刷牌 |
  /// | 时钟被拨快 | 允许，但会锁住后续日期（防作弊优先） |
  static bool canDraw({required DateTime now, required Draw? lastDraw}) {
    if (lastDraw == null) return true;
    final today = dateKey(now);
    final last = lastDraw.localDate;
    if (today == last) return false;
    if (today.compareTo(last) < 0) return false;
    return true;
  }

  /// 面向用户的解释：为什么今天不能再抽。
  /// 返回 null 表示可以抽。
  static String? blockedReason({required DateTime now, required Draw? lastDraw}) {
    if (canDraw(now: now, lastDraw: lastDraw)) return null;
    if (lastDraw == null) return null;
    final today = dateKey(now);
    if (today.compareTo(lastDraw.localDate) < 0) {
      // 时钟回拨或拨快后的锁定
      return 'Today is already lit.';
    }
    return 'Today is already lit.';
  }
}
