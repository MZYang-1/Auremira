import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tools/checker/ui_string_scanner.dart';

void main() {
  late Directory temp;

  setUp(() => temp = Directory.systemTemp.createTempSync('aurea_scan_'));
  tearDown(() => temp.deleteSync(recursive: true));

  List<String> textsOf(String source) {
    final file = File('${temp.path}/sample.dart')..writeAsStringSync(source);
    return extractDartStrings(file).map((s) => s.text).toList();
  }

  test('提取普通字符串字面量', () {
    final texts = textsOf('''
void main() {
  const a = 'Press and hold';
  const b = "Keep it";
  print(a + b);
}
''');
    expect(texts, containsAll(['Press and hold', 'Keep it']));
  });

  test('忽略行注释与块注释里的文字', () {
    final texts = textsOf('''
// this comment mentions luck
/* block comment mentions tarot */
void main() {
  const a = 'Press and hold'; // trailing luck comment
  print(a);
}
''');
    expect(texts, ['Press and hold']);
  });

  test('不会把 https:// 里的 // 当成注释', () {
    final texts = textsOf('''
void main() {
  const url = 'https://apps.apple.com/app/id123';
  print(url);
}
''');
    expect(texts, ['https://apps.apple.com/app/id123']);
  });

  test('忽略 import / export / part 行', () {
    final texts = textsOf('''
import 'package:flutter/material.dart';
export 'src/foo.dart';
part 'foo.g.dart';
void main() {
  const a = 'Keep it';
  print(a);
}
''');
    expect(texts, ['Keep it']);
  });

  test('忽略 assets 资源路径', () {
    final texts = textsOf('''
void main() {
  const p = 'assets/content/deck.json';
  print(p);
}
''');
    expect(texts, isEmpty);
  });

  test('处理转义字符与三引号', () {
    final texts = textsOf(r"""
void main() {
  const a = 'It\'s here';
  const b = '''
multi line luck
''';
  print(a + b);
}
""");
    expect(texts.any((t) => t.contains("It's here")), isTrue);
    expect(texts.any((t) => t.contains('multi line')), isTrue);
  });

  test('记录行号', () {
    final file = File('${temp.path}/lines.dart')
      ..writeAsStringSync('''
void main() {
  const a = 'first';
  const b = 'second';
  print(a + b);
}
''');
    final strings = extractDartStrings(file);
    expect(strings.map((s) => s.line), [2, 3]);
  });
}
