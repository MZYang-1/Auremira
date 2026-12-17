import 'dart:io';

/// 词表加载与匹配（前端详细设计 §8.4.3）。
///
/// 匹配规则：按**词边界、不区分大小写**，避免 `sign` 命中 `design`。
class BannedMatch {
  const BannedMatch({
    required this.category,
    required this.word,
    required this.offset,
  });

  final String category;
  final String word;
  final int offset;

  @override
  String toString() => '"$word" ($category)';
}

class Wordlists {
  Wordlists({required this.byCategory, required this.allowlist});

  /// 类别 → 词表
  final Map<String, List<String>> byCategory;

  /// 技术标识符白名单（小写）
  final Set<String> allowlist;

  static const Map<String, String> categoryFiles = {
    'predict': 'banned_predict.txt',
    'promise': 'banned_promise.txt',
    'clinical': 'banned_clinical.txt',
    'divination': 'banned_divination.txt',
    'religion': 'banned_religion.txt',
    'pressure': 'banned_pressure.txt',
  };

  final Map<String, RegExp> _regexCache = {};

  static Wordlists load(Directory dir) {
    final byCategory = <String, List<String>>{};
    for (final entry in categoryFiles.entries) {
      final file = File('${dir.path}/${entry.value}');
      if (!file.existsSync()) {
        throw StateError('缺少词表文件：${file.path}');
      }
      byCategory[entry.key] = _readLines(file);
    }

    final allowFile = File('${dir.path}/allowlist.txt');
    final allowlist = <String>{};
    if (allowFile.existsSync()) {
      for (final line in _readLines(allowFile)) {
        final parts = line.split('|');
        if (parts.length < 3) {
          throw StateError(
            'allowlist.txt 格式错误（应为 `词|理由|批准人`）：$line',
          );
        }
        allowlist.add(parts.first.trim().toLowerCase());
      }
    }

    return Wordlists(byCategory: byCategory, allowlist: allowlist);
  }

  static List<String> _readLines(File file) {
    return file
        .readAsLinesSync()
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty && !l.startsWith('#'))
        .toList(growable: false);
  }

  RegExp _regexFor(String word) {
    return _regexCache.putIfAbsent(
      word,
      () => RegExp('\\b${RegExp.escape(word)}\\b', caseSensitive: false),
    );
  }

  /// 扫描文本。返回命中的词（每个词只记第一次命中）。
  List<BannedMatch> scan(String text, {Set<String>? categories}) {
    final matches = <BannedMatch>[];
    for (final entry in byCategory.entries) {
      if (categories != null && !categories.contains(entry.key)) continue;
      for (final word in entry.value) {
        if (allowlist.contains(word.toLowerCase())) continue;
        final m = _regexFor(word).firstMatch(text);
        if (m != null) {
          matches.add(
            BannedMatch(category: entry.key, word: word, offset: m.start),
          );
        }
      }
    }
    return matches;
  }
}
