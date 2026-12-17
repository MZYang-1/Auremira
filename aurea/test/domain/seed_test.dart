import 'package:aurea/domain/pure/fnv.dart';
import 'package:aurea/domain/pure/seed.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('fnv1a64', () {
    test('空串基准值', () {
      expect(fnv1a64(''), -3750763034362895579);
    });
  });

  group('seedFromBirthday', () {
    // ⚠️ 基准测试：这些值一旦变化，所有老用户的灵物都会变。
    // 算法禁止修改（前端详细设计 §6.2）。要换算法必须新增 V2 并保留 V1。
    test('基准值锁定（禁止修改算法）', () {
      expect(seedFromBirthday('1996-06-15'), 1856408136);
      expect(seedFromBirthday('2000-01-01'), 855064849);
      expect(seedFromBirthday('1990-12-31'), 1801721131);
    });

    test('同一天永远同一种子', () {
      expect(
        seedFromBirthday('1996-06-15'),
        seedFromBirthday('1996-06-15'),
      );
    });

    test('不同生日种子不同', () {
      final seeds = {
        seedFromBirthday('1996-06-15'),
        seedFromBirthday('1996-06-16'),
        seedFromBirthday('1997-06-15'),
      };
      expect(seeds.length, 3);
    });

    test('种子恒为非负（31 位以内）', () {
      for (var i = 0; i < 500; i++) {
        final seed = seedFromBirthday('2000-01-${i % 28 + 1}');
        expect(seed, greaterThanOrEqualTo(0));
        expect(seed, lessThanOrEqualTo(0x7FFFFFFF));
      }
    });
  });

  group('variantOfSeed', () {
    test('落在 0–4', () {
      for (var seed = 0; seed < 50; seed++) {
        final v = variantOfSeed(seed);
        expect(v, inInclusiveRange(0, 4));
      }
    });
  });
}
