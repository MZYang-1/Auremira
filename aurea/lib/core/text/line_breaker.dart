import 'package:flutter/painting.dart';

/// 断行器 —— 阅读页与分享卡片**共用同一套断行**（设计规范 §11、§8）。
///
/// 两条轨各写一套断行是明确禁止的：用户会认为"分享出去的和我看到的不一样"。
///
/// 规则（设计规范 §11）：
/// - 主文案居中排版，**每行 ≤ [maxCharsPerLine]（默认 34）字符**
/// - **优先按句断行**：一句话能放进一行就不拆它（整段贪心断行会把
///   `Nothing is wrong. You are just early.` 切成 `…You are just` / `early.`，很难看）
/// - 单句超宽时按词断，并对同一句的多行做**宽度平衡**（二分找"行数不变的最小宽度"）
/// - **避免孤词**：末行只剩一个词时，把上一行的末词挪下来
///
/// 测量一律走 [TextPainter]，因此与实际渲染完全一致（含动态字号缩放）。
class LineBreaker {
  const LineBreaker({
    required this.style,
    required this.maxWidth,
    this.textScaler = TextScaler.noScaling,
    this.maxCharsPerLine = 34,
    this.textDirection = TextDirection.ltr,
  }) : assert(maxWidth > 0, 'maxWidth 必须为正'),
       assert(maxCharsPerLine > 0, 'maxCharsPerLine 必须为正');

  final TextStyle style;
  final double maxWidth;

  /// 动态字号缩放。阅读页必须传 `MediaQuery.textScalerOf(context)`，
  /// 否则大字号用户会看到与实际渲染不一致的断行。
  final TextScaler textScaler;

  final int maxCharsPerLine;
  final TextDirection textDirection;

  /// 把一段文案断成行。返回的每行已去除首尾空白。
  List<String> breakLines(String text) {
    final normalized = text.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (normalized.isEmpty) return const <String>[];

    final lines = <String>[];
    var current = '';

    for (final sentence in _splitSentences(normalized)) {
      final candidate = current.isEmpty ? sentence : '$current $sentence';
      if (fits(candidate)) {
        current = candidate;
        continue;
      }
      if (current.isNotEmpty) {
        lines.add(current);
        current = '';
      }
      if (fits(sentence)) {
        current = sentence;
        continue;
      }
      final parts = _breakSentence(sentence);
      lines.addAll(parts.take(parts.length - 1));
      current = parts.last;
    }
    if (current.isNotEmpty) lines.add(current);

    return _avoidOrphan(lines);
  }

  /// 单行文本的渲染宽度（不换行）。
  double measure(String text) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: textDirection,
      textScaler: textScaler,
      maxLines: 1,
    )..layout();
    final width = painter.width;
    painter.dispose();
    return width;
  }

  /// 是否能放进一行：字符数与宽度都要满足。
  bool fits(String text) => _fitsWithin(text, maxWidth);

  bool _fitsWithin(String text, double width) =>
      text.length <= maxCharsPerLine && measure(text) <= width;

  // ---- 句子切分 ----

  /// 按句末标点（. ! ? …）切分，标点留在句尾。
  ///
  /// 不用正则 lookbehind（Dart 的 RegExp 不支持），手写状态机更可控。
  static List<String> _splitSentences(String text) {
    final out = <String>[];
    final buffer = StringBuffer();
    for (var i = 0; i < text.length; i++) {
      final ch = text[i];
      buffer.write(ch);
      final isEnd = ch == '.' || ch == '!' || ch == '?' || ch == '…';
      if (!isEnd) continue;
      final next = i + 1 < text.length ? text[i + 1] : null;
      if (next == null || next == ' ') {
        final sentence = buffer.toString().trim();
        if (sentence.isNotEmpty) out.add(sentence);
        buffer.clear();
      }
    }
    final rest = buffer.toString().trim();
    if (rest.isNotEmpty) out.add(rest);
    return out;
  }

  // ---- 单句按词断行 + 平衡 ----

  List<String> _breakSentence(String sentence) {
    final words = sentence.split(' ').where((w) => w.isNotEmpty).toList();
    if (words.isEmpty) return <String>[sentence];

    var best = _greedy(words, maxWidth);
    if (best.length <= 1) return best;

    // 二分找"行数不变的最窄宽度"，让各行长度接近（避免末行孤词）
    var lo = _minBalanceWidth(words);
    var hi = maxWidth;
    for (var i = 0; i < 12; i++) {
      final mid = (lo + hi) / 2;
      final candidate = _greedy(words, mid);
      if (candidate.length <= best.length) {
        hi = mid;
        best = candidate;
      } else {
        lo = mid;
      }
    }
    return best;
  }

  List<String> _greedy(List<String> words, double width) {
    final lines = <String>[];
    var current = '';
    for (final word in words) {
      if (current.isEmpty) {
        current = word;
        continue;
      }
      final candidate = '$current $word';
      if (_fitsWithin(candidate, width)) {
        current = candidate;
      } else {
        lines.add(current);
        current = word;
      }
    }
    if (current.isNotEmpty) lines.add(current);
    return lines;
  }

  double _minBalanceWidth(List<String> words) {
    var longest = 0.0;
    for (final w in words) {
      final width = measure(w);
      if (width > longest) longest = width;
    }
    final floor = maxWidth * 0.35;
    return longest > floor ? longest : floor;
  }

  // ---- 孤词处理 ----

  static int _wordCount(String line) =>
      line.split(' ').where((w) => w.isNotEmpty).length;

  List<String> _avoidOrphan(List<String> lines) {
    if (lines.length < 2) return lines;
    final result = List<String>.of(lines);
    final last = result.length - 1;
    if (_wordCount(result[last]) > 1) return result;

    final prevWords = result[last - 1].split(' ');
    if (prevWords.length < 2) return result;

    final moved = '${prevWords.last} ${result[last]}';
    if (!fits(moved)) return result;

    result[last - 1] = prevWords.sublist(0, prevWords.length - 1).join(' ');
    result[last] = moved;
    return result;
  }
}
