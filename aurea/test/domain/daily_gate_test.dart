import 'package:aurea/domain/pure/daily_gate.dart';
import 'package:aurea/domain/models/draw.dart';
import 'package:aurea/domain/models/enums.dart';
import 'package:flutter_test/flutter_test.dart';

Draw _draw(String localDate) => Draw(
  localDate: localDate,
  cardId: 'stillness',
  orientation: Orientation.upright,
  register: Register.blunt,
  copyId: 'stillness.upright.blunt',
  copyRevision: 1,
  contentVersion: 1,
  objectId: 'ember',
  drawnAtMs: 0,
);

void main() {
  group('dateKey', () {
    test('补零到 YYYY-MM-DD', () {
      expect(DailyGate.dateKey(DateTime(2026, 1, 5)), '2026-01-05');
      expect(DailyGate.dateKey(DateTime(2026, 12, 31)), '2026-12-31');
    });
  });

  group('canDraw', () {
    test('首次使用允许', () {
      expect(
        DailyGate.canDraw(now: DateTime(2026, 12, 8, 9), lastDraw: null),
        isTrue,
      );
    });

    test('同一天重复打开被拒绝', () {
      final last = _draw('2026-12-08');
      expect(
        DailyGate.canDraw(now: DateTime(2026, 12, 8, 23, 59), lastDraw: last),
        isFalse,
      );
    });

    test('跨过本地 0 点后允许', () {
      final last = _draw('2026-12-08');
      expect(
        DailyGate.canDraw(now: DateTime(2026, 12, 9, 0, 1), lastDraw: last),
        isTrue,
      );
    });

    test('时钟被回拨时拒绝（防刷牌）', () {
      final last = _draw('2026-12-08');
      expect(
        DailyGate.canDraw(now: DateTime(2026, 12, 7, 10), lastDraw: last),
        isFalse,
      );
    });

    test('时钟被拨快后允许一次，但随后被锁', () {
      final future = _draw('2026-12-20');
      // 拨快当天允许
      expect(
        DailyGate.canDraw(now: DateTime(2026, 12, 20, 8), lastDraw: null),
        isTrue,
      );
      // 真实日期到来时（早于记录日期）被锁
      expect(
        DailyGate.canDraw(now: DateTime(2026, 12, 10, 8), lastDraw: future),
        isFalse,
      );
    });

    test('夏令时切换日（23/25 小时）不受影响', () {
      // 用本地日期字符串判定，小时数变化不影响结果
      final last = _draw('2026-03-08');
      expect(
        DailyGate.canDraw(now: DateTime(2026, 3, 9, 0, 30), lastDraw: last),
        isTrue,
      );
      expect(
        DailyGate.canDraw(now: DateTime(2026, 3, 8, 23, 30), lastDraw: last),
        isFalse,
      );
    });

    test('blockedReason 在被锁时给出说明', () {
      final last = _draw('2026-12-08');
      expect(
        DailyGate.blockedReason(
          now: DateTime(2026, 12, 8, 12),
          lastDraw: last,
        ),
        isNotNull,
      );
      expect(
        DailyGate.blockedReason(
          now: DateTime(2026, 12, 9, 12),
          lastDraw: last,
        ),
        isNull,
      );
    });
  });
}
