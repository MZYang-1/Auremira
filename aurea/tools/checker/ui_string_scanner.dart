import 'dart:io';

/// 从 Dart 源码中提取**字符串字面量**（R21 用）。
///
/// 用一个小状态机处理注释与字符串，避免把 `// 注释里的 luck` 当成 UI 文案，
/// 也避免把 `https://` 里的 `//` 当成注释起点。
class UiString {
  const UiString({required this.file, required this.line, required this.text});

  final String file;
  final int line;
  final String text;
}

List<UiString> extractDartStrings(File file) {
  final source = file.readAsStringSync();
  final result = <UiString>[];
  final lines = source.split('\n');

  var i = 0;
  var line = 1;
  var inLineComment = false;
  var inBlockComment = false;
  String? quote; // 当前字符串的引号（' 或 "），null 表示不在字符串里
  var raw = false;
  final buffer = StringBuffer();
  var startLine = 1;

  while (i < source.length) {
    final c = source[i];
    final next = i + 1 < source.length ? source[i + 1] : '';

    if (c == '\n') {
      line++;
      inLineComment = false;
      if (quote != null && quote.length == 1) {
        // 单行字符串不跨行；异常源码，直接收尾
        result.add(UiString(file: file.path, line: startLine, text: buffer.toString()));
        buffer.clear();
        quote = null;
      }
      i++;
      continue;
    }

    if (inLineComment) {
      i++;
      continue;
    }
    if (inBlockComment) {
      if (c == '*' && next == '/') {
        inBlockComment = false;
        i += 2;
        continue;
      }
      i++;
      continue;
    }

    if (quote == null) {
      if (c == '/' && next == '/') {
        inLineComment = true;
        i += 2;
        continue;
      }
      if (c == '/' && next == '*') {
        inBlockComment = true;
        i += 2;
        continue;
      }
      // raw 字符串前缀
      if ((c == 'r') &&
          (next == "'" || next == '"') &&
          _isRawPrefix(source, i)) {
        raw = true;
        i++;
        continue;
      }
      if (c == "'" || c == '"') {
        // 三引号
        if (next == c && i + 2 < source.length && source[i + 2] == c) {
          quote = '$c$c$c';
          i += 3;
        } else {
          quote = c;
          i++;
        }
        raw = false;
        startLine = line;
        buffer.clear();
        continue;
      }
      i++;
      continue;
    }

    // 字符串内部
    if (!raw && c == '\\' && i + 1 < source.length) {
      // 解转义：`\'` 才是文案里的 `'`，不能把反斜杠原样留在结果里
      buffer.write(_unescape(source[i + 1]));
      i += 2;
      continue;
    }
    if (quote.length == 3) {
      if (c == quote[0] &&
          next == quote[0] &&
          i + 2 < source.length &&
          source[i + 2] == quote[0]) {
        result.add(
          UiString(file: file.path, line: startLine, text: buffer.toString()),
        );
        buffer.clear();
        quote = null;
        i += 3;
        continue;
      }
    } else if (c == quote) {
      result.add(
        UiString(file: file.path, line: startLine, text: buffer.toString()),
      );
      buffer.clear();
      quote = null;
      i++;
      continue;
    }
    buffer.write(c);
    i++;
  }

  // 过滤：import / export / part 行、纯路径、纯标识符
  return result.where((s) {
    final trimmed = lines[s.line - 1].trimLeft();
    if (trimmed.startsWith('import ') ||
        trimmed.startsWith('export ') ||
        trimmed.startsWith('part ')) {
      return false;
    }
    if (s.text.isEmpty) return false;
    // 资源路径不是用户可见文案
    if (RegExp(r'^assets/').hasMatch(s.text)) return false;
    return true;
  }).toList(growable: false);
}

bool _isRawPrefix(String source, int index) {
  if (index == 0) return true;
  final prev = source[index - 1];
  return !(RegExp(r'[A-Za-z0-9_$]').hasMatch(prev));
}

/// 单字符转义解码（只处理会影响禁用词匹配与可读性的几种）。
String _unescape(String c) {
  switch (c) {
    case 'n':
      return '\n';
    case 't':
      return '\t';
    case 'r':
      return '\r';
    case "'":
    case '"':
    case r'\':
    case r'$':
      return c;
    default:
      // 未知转义（\u{...} 等）保守起见原样保留反斜杠
      return '\\$c';
  }
}
