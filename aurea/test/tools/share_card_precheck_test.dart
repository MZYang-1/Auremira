import 'dart:convert';
import 'dart:io';

import 'package:aurea/core/text/line_breaker.dart';
import 'package:aurea/core/tokens/aurea_type.dart';
import 'package:flutter/painting.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// R23 分享卡片排版预检（前端详细设计 §8.4.1）。
///
/// 全量 `active` 文案在**分享卡片规格**（衬线 28pt、最大宽 560）下必须 ≤5 行；
/// 6 行需要降字号，>6 行属内容缺陷（应上报 `copy_overflow`）。
///
/// **前置条件**：字体文件入包。测试字体（等宽方块字）度量与 Cormorant Garamond
/// 差异过大，结论无意义，因此字体未入包时整条跳过。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final fontFile = File('assets/fonts/CormorantGaramond-400.ttf');
  final hasFont = fontFile.existsSync();

  test(
    'R23 全量 active 文案在 560 宽 / 28pt 下 ≤5 行',
    () async {
      final bytes = await fontFile.readAsBytes();
      final loader = FontLoader(AureaType.serif)
        ..addFont(Future.value(ByteData.sublistView(bytes)));
      await loader.load();

      final raw = jsonDecode(
        File('assets/content/copy_en.json').readAsStringSync(),
      ) as Map<String, dynamic>;
      final copies = (raw['copies'] as List)
          .cast<Map<String, dynamic>>()
          .where((c) => c['status'] == 'active')
          .toList();

      const style = TextStyle(
        fontFamily: AureaType.serif,
        fontSize: 28,
        height: 40 / 28,
        letterSpacing: -0.2,
      );
      const breaker = LineBreaker(style: style, maxWidth: 560);

      final overflow = <String>[];
      for (final copy in copies) {
        final lines = breaker.breakLines(copy['text'] as String);
        if (lines.length > 5) {
          overflow.add('${copy['id']} → ${lines.length} 行');
        }
      }

      expect(
        overflow,
        isEmpty,
        reason: '以下文案在分享卡片上超过 5 行（>6 行属内容缺陷，需上报 copy_overflow）：\n'
            '${overflow.join('\n')}',
      );
    },
    skip: hasFont
        ? null
        : '字体未入包（assets/fonts/CormorantGaramond-400.ttf），'
              'R23 预检待字体到位后启用',
  );
}
