/// 生日输入校验（前端详细设计 §9 S2）。
///
/// 边界：不早于 1900-01-01，不晚于今天（本地日期）。
/// **生日只用于本地 seed，不进埋点、不出设备。**
library;

class BirthdayValidation {
  const BirthdayValidation._();

  static const int minYear = 1900;

  /// 默认停在 1996-06-15 附近，避免用户滚动太久（§9 S2）。
  static final DateTime suggested = DateTime(1996, 6, 15);

  /// 返回 null 表示合法，否则返回错误说明的 key（UI 自行决定文案）。
  static String? invalidReason(DateTime birthday, {required DateTime now}) {
    final date = DateTime(birthday.year, birthday.month, birthday.day);
    final today = DateTime(now.year, now.month, now.day);
    if (date.year < minYear) return 'tooEarly';
    if (date.isAfter(today)) return 'inFuture';
    return null;
  }

  /// 格式化为 'YYYY-MM-DD'（与 seed 输入、数据库存储一致）。
  /// **不用 DateTime.toIso8601String**，后者带时间与时区。
  static String toKey(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';
}
