import 'package:aurea/domain/models/draw.dart';
import 'package:aurea/domain/models/enums.dart';
import 'package:aurea/domain/pure/draw_engine.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/test_deck.dart';

void main() {
  final deck = buildTestDeck();

  Draw drawOn({
    required String date,
    List<String> recentCardIds = const [],
    List<Register> recentRegisters = const [],
    int seed = 987654,
  }) {
    return DrawEngine.draw(
      profileSeed: seed,
      localDate: date,
      recentCardIds: recentCardIds,
      recentRegisters: recentRegisters,
      objectId: 'ember',
      drawnAtMs: 0,
      deck: deck,
    );
  }

  group('确定性', () {
    test('同输入永远同结果（1000 次）', () {
      final first = drawOn(date: '2026-12-08');
      for (var i = 0; i < 1000; i++) {
        final again = drawOn(date: '2026-12-08');
        expect(again.cardId, first.cardId);
        expect(again.orientation, first.orientation);
        expect(again.register, first.register);
        expect(again.copyId, first.copyId);
      }
    });

    test('不同日期结果不同（大概率）', () {
      final ids = {
        for (var d = 1; d <= 28; d++)
          drawOn(date: '2026-12-${d.toString().padLeft(2, '0')}').cardId,
      };
      expect(ids.length, greaterThan(5));
    });

    test('copyId 与 cardId/orientation/register 一致', () {
      final draw = drawOn(date: '2026-12-08');
      expect(
        draw.copyId,
        '${draw.cardId}.${draw.orientation.name}.${draw.register.name}',
      );
      expect(draw.contentVersion, deck.contentVersion);
    });
  });

  group('30 天不重复', () {
    test('连续 30 天无重复牌', () {
      final history = <String>[];
      final drawn = <String>[];
      for (var d = 1; d <= 30; d++) {
        final date = '2026-11-${d.toString().padLeft(2, '0')}';
        final result = drawOn(date: date, recentCardIds: history);
        expect(drawn, isNot(contains(result.cardId)));
        drawn.add(result.cardId);
        history.add(result.cardId);
      }
      expect(drawn.toSet().length, 30);
    });

    test('牌池被排空时兜底不崩', () {
      final all = deck.cards.map((c) => c.id).toList();
      final result = drawOn(date: '2026-12-08', recentCardIds: all);
      expect(all, contains(result.cardId));
    });
  });

  group('朝向分布', () {
    test('Shadow 约 40%（容差 ±2%）', () {
      var shadow = 0;
      const samples = 20000;
      for (var i = 0; i < samples; i++) {
        final result = drawOn(
          date: '2026-01-01',
          seed: 1000 + i, // 换 seed 制造独立样本
        );
        if (result.orientation == Orientation.shadow) shadow++;
      }
      final ratio = shadow / samples;
      expect(ratio, closeTo(DrawEngine.shadowPercent / 100, 0.02));
    });
  });

  group('寄存器', () {
    test('三种寄存器都会出现', () {
      final seen = <Register>{};
      for (var i = 0; i < 200; i++) {
        seen.add(drawOn(date: '2026-02-01', seed: 5000 + i).register);
      }
      expect(seen.length, Register.values.length);
    });

    test('最近两天同一寄存器时，第三天不再重复', () {
      for (var i = 0; i < 200; i++) {
        final result = drawOn(
          date: '2026-03-01',
          seed: 7000 + i,
          recentRegisters: const [Register.blunt, Register.blunt],
        );
        expect(result.register, isNot(Register.blunt));
      }
    });
  });
}
