import 'package:aurea/domain/pure/birthday.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime(2026, 12, 10);

  test('合法生日返回 null', () {
    expect(
      BirthdayValidation.invalidReason(DateTime(1996, 6, 15), now: now),
      isNull,
    );
    expect(
      BirthdayValidation.invalidReason(DateTime(2026, 12, 10), now: now),
      isNull,
    );
  });

  test('早于 1900 被拒绝', () {
    expect(
      BirthdayValidation.invalidReason(DateTime(1899, 12, 31), now: now),
      'tooEarly',
    );
  });

  test('晚于今天被拒绝', () {
    expect(
      BirthdayValidation.invalidReason(DateTime(2026, 12, 11), now: now),
      'inFuture',
    );
  });

  test('toKey 固定补零，不用 toIso8601String', () {
    expect(BirthdayValidation.toKey(DateTime(1996, 6, 5)), '1996-06-05');
    expect(BirthdayValidation.toKey(DateTime(2000, 12, 31)), '2000-12-31');
  });
}
