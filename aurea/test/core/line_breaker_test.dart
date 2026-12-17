import 'package:aurea/core/text/line_breaker.dart';
import 'package:aurea/core/tokens/aurea_type.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

/// 断行器单测（设计规范 §11 排版规则）。
///
/// 断行是"文案护城河"的最后一道工序：读起来顺不顺，断行占一半。
///
/// **测试字体说明**：字体文件尚未入包，`flutter test` 用的是测试字体（等宽方块字），
/// 度量比 Cormorant Garamond 宽得多。因此这里所有宽度都**按测量结果反推**，
/// 只断言结构性质（不拆句、不超字符上限、无孤词、不丢词），不写死像素值。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  /// 以"某段参考文本的渲染宽度 × ratio"作为 maxWidth，保证与字体度量无关。
  LineBreaker breakerFor(
    String reference, {
    double ratio = 1.0,
    int maxChars = 34,
    TextScaler scaler = TextScaler.noScaling,
  }) {
    final probe = LineBreaker(
      style: AureaType.reading,
      maxWidth: 10000,
      textScaler: scaler,
      maxCharsPerLine: 1000,
    );
    return LineBreaker(
      style: AureaType.reading,
      maxWidth: probe.measure(reference) * ratio,
      textScaler: scaler,
      maxCharsPerLine: maxChars,
    );
  }

  group('基本行为', () {
    test('空串与纯空白返回空列表', () {
      expect(breakerFor('x').breakLines(''), isEmpty);
      expect(breakerFor('x').breakLines('   \n  '), isEmpty);
    });

    test('短文案不拆行', () {
      expect(
        breakerFor('Nothing is wrong.', ratio: 3).breakLines('Nothing is wrong.'),
        ['Nothing is wrong.'],
      );
    });

    test('多余空白先归一化', () {
      expect(
        breakerFor('Nothing is wrong.', ratio: 3)
            .breakLines('  Nothing   is\n wrong. '),
        ['Nothing is wrong.'],
      );
    });

    test('不丢词：断行结果拼回原文', () {
      const text =
          'Nothing is wrong. You are just early. Stop treating the quiet like a warning.';
      expect(breakerFor(text, ratio: 0.5).breakLines(text).join(' '), text);
    });

    test('单个超长词独占一行，不会死循环', () {
      final lines = breakerFor('x', ratio: 0.01).breakLines('Supercalifragilistic');
      expect(lines, ['Supercalifragilistic']);
    });
  });

  group('排版规则', () {
    test('优先按句断行：能放进一行的句子不拆', () {
      const text =
          'Nothing is wrong. You are just early. Stop treating the quiet like a warning.';
      // 宽度按"两个短句之一"取：单句放得下，两句合起来超 34 字符上限
      final lines = breakerFor('You are just early.', ratio: 1.1).breakLines(text);

      expect(lines[0], 'Nothing is wrong.');
      expect(lines[1], 'You are just early.');
      // 第三句 43 字符 > 34，必须按词断成多行（宽度越窄行数越多）
      expect(lines.length, greaterThanOrEqualTo(4));
      expect(lines.sublist(2).join(' '), 'Stop treating the quiet like a warning.');
      expect(lines.join(' '), text);
      expect(lines.last.split(' ').length, greaterThanOrEqualTo(2));
    });

    test('每行不超过 34 字符', () {
      const text =
          'You have been calling it peace. It is actually avoidance, and you have known for a while.';
      for (final line in breakerFor(text, ratio: 2).breakLines(text)) {
        expect(line.length, lessThanOrEqualTo(34), reason: line);
      }
    });

    test('末行不出现孤词（把上一行末词挪下来）', () {
      // 字符上限 10 → 贪心断行会得到 "aaaa bbbb" / "cccc dddd" / "eeee"（末行孤词）
      final breaker = breakerFor('x', ratio: 100, maxChars: 10);
      final lines = breaker.breakLines('aaaa bbbb cccc dddd eeee');

      expect(lines.last.split(' ').length, greaterThanOrEqualTo(2));
      expect(lines.join(' '), 'aaaa bbbb cccc dddd eeee');
      for (final line in lines) {
        expect(line.length, lessThanOrEqualTo(10), reason: line);
      }
    });

    test('单句多行时做宽度平衡（各行长度接近）', () {
      const text =
          'You keep waiting to feel ready and readiness was never a feeling at all';
      final lines = breakerFor(text, ratio: 0.4).breakLines(text);

      expect(lines.length, greaterThanOrEqualTo(2));
      final lengths = lines.map((l) => l.length).toList();
      final maxLen = lengths.reduce((a, b) => a > b ? a : b);
      final minLen = lengths.reduce((a, b) => a < b ? a : b);
      // 平衡后最长与最短行不应相差过大（未平衡时末行往往只剩一两个词）
      expect(maxLen - minLen, lessThanOrEqualTo(16));
    });
  });

  group('动态字号', () {
    test('放大字号后行数不减', () {
      const text =
          'Nothing is wrong. You are just early. Stop treating the quiet like a warning.';
      final base = breakerFor(text, ratio: 0.5).breakLines(text).length;
      final scaled = breakerFor(
        text,
        ratio: 0.5,
        scaler: const TextScaler.linear(1.4),
      ).breakLines(text).length;

      expect(scaled, greaterThanOrEqualTo(base));
    });

    test('字号参与宽度测量', () {
      const text = 'Nothing is wrong.';
      final normal = breakerFor(text, ratio: 3).measure(text);
      final scaled = breakerFor(
        text,
        ratio: 3,
        scaler: const TextScaler.linear(1.4),
      ).measure(text);

      expect(scaled, greaterThan(normal));
    });
  });

  group('宽度约束', () {
    test('任何一行的渲染宽度都不超过 maxWidth（单字词除外）', () {
      const text =
          'You have been calling it peace. It is actually avoidance, and you have known for a while.';
      final breaker = breakerFor(text, ratio: 0.6);
      final maxWidth = breaker.maxWidth;
      for (final line in breaker.breakLines(text)) {
        if (line.contains(' ')) {
          expect(breaker.measure(line), lessThanOrEqualTo(maxWidth), reason: line);
        }
      }
    });
  });
}
