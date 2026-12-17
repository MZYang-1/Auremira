import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tools/checker/content_checker.dart';
import '../../tools/checker/wordlists.dart';

/// 校验器自测（前端详细设计 §8.4.4）：每条规则至少一个反例。
///
/// 校验器如果自己坏了却没人知道，等于没有防线。

Wordlists _wordlists() => Wordlists(
  byCategory: {
    'predict': ['will', 'soon'],
    'promise': ['luck', 'fortune'],
    'clinical': ['anxiety'],
    'divination': ['tarot', 'reading'],
    'religion': ['bless'],
    'pressure': ['streak', 'miss you'],
  },
  allowlist: const {},
);

const List<String> _orientations = ['upright', 'shadow'];
const List<String> _registers = ['blunt', 'hushed', 'bright'];

String _categoryOf(int i) => i < 16
    ? 'state'
    : i < 28
    ? 'action'
    : i < 38
    ? 'relation'
    : 'shift';

/// 牌 id 必须匹配 `^[a-z]+$`（R01），所以用双字母编码而不是 `card0`…`card47`。
const String _alphabet = 'abcdefghijklmnopqrstuvwxyz';
String _cardId(int i) => '${_alphabet[i ~/ 26]}${_alphabet[i % 26]}';

Map<String, dynamic> _deck() => {
  'version': 1,
  'cards': [
    for (var i = 0; i < 48; i++)
      {
        'id': _cardId(i),
        'name': 'Card $i',
        'category': _categoryOf(i),
        'art': 'assets/card_art/${_cardId(i)}.webp',
        'tags': ['${_cardId(i)}one', '${_cardId(i)}two', '${_cardId(i)}three'],
      },
  ],
};

Map<String, dynamic> _copy() => {
  'contentVersion': 1,
  'locale': 'en',
  'deckVersion': 1,
  'generatedAt': '2026-12-08',
  'copies': [
    for (var i = 0; i < 48; i++)
      for (final o in _orientations)
        for (final r in _registers)
          {
            'id': '${_cardId(i)}.$o.$r',
            'cardId': _cardId(i),
            'orientation': o,
            'register': r,
            'text': '$o line $i about ${_cardId(i)} in the $r voice.',
            'actions': [
              'First $o action for ${_cardId(i)}.',
              'Second $o action for ${_cardId(i)}.',
              'Third $o action for ${_cardId(i)}.',
            ],
            'revision': 1,
            'status': 'active',
            'firstPublishedAt': '2026-12-08',
          },
  ],
};

Map<String, dynamic> _objects() => {
  'version': 1,
  'objects': [
    {
      'id': 'ember',
      'name': 'Ember',
      'sku': null,
      'unlockType': 'free',
      'priceTier': 'Free',
      'sortOrder': 1,
      'description': 'A cluster of slow-burning crystal.',
      'assets': {'preview': 'assets/objects/ember_preview.webp'},
    },
    {
      'id': 'tide',
      'name': 'Tide',
      'sku': 'aurea.object.tide',
      'unlockType': 'paid',
      'priceTier': r'$2.99',
      'sortOrder': 2,
      'description': 'A liquid sphere that never quite settles.',
      'assets': {'preview': 'assets/objects/tide_preview.webp'},
    },
  ],
};

Map<String, dynamic> _notifications() => {
  'version': 1,
  'locale': 'en',
  'lines': [for (var i = 0; i < 30; i++) 'Notice line $i for today.'],
};

void _writeJson(String path, Map<String, dynamic> data) {
  final file = File(path);
  file.parent.createSync(recursive: true);
  file.writeAsStringSync(jsonEncode(data));
}

/// 写一份完整的临时工程并运行校验器。
CheckReport run({
  Map<String, dynamic>? deck,
  Map<String, dynamic>? copy,
  Map<String, dynamic>? objects,
  Map<String, dynamic>? notifications,
  List<String>? manifestSkus,
  Map<String, dynamic>? history,
  String? uiDartSource,
  bool skipAssets = true,
  String? only,
}) {
  final dir = Directory.systemTemp.createTempSync('aurea_check_');
  addTearDown(() => dir.deleteSync(recursive: true));

  _writeJson('${dir.path}/assets/content/deck.json', deck ?? _deck());
  _writeJson('${dir.path}/assets/content/copy_en.json', copy ?? _copy());
  _writeJson('${dir.path}/assets/content/objects.json', objects ?? _objects());
  _writeJson(
    '${dir.path}/assets/content/notifications_en.json',
    notifications ?? _notifications(),
  );
  _writeJson('${dir.path}/tools/sku_manifest.json', {
    'skus': manifestSkus ?? const ['aurea.object.tide'],
  });
  if (history != null) {
    _writeJson('${dir.path}/tools/copy_history.json', history);
  }
  if (uiDartSource != null) {
    Directory('${dir.path}/lib').createSync(recursive: true);
    File('${dir.path}/lib/ui.dart').writeAsStringSync(uiDartSource);
  }

  final checker = ContentChecker(root: dir, wordlists: _wordlists());
  return checker.run(skipAssets: skipAssets, only: only);
}

bool hasRule(CheckReport report, String rule, {String? level}) => report
    .findings
    .any((f) => f.rule == rule && (level == null || f.level == level));

/// 深拷贝一份文案 JSON，便于逐条改坏
Map<String, dynamic> copyWithMutation(void Function(List<dynamic> copies) mutate) {
  final json = jsonDecode(jsonEncode(_copy())) as Map<String, dynamic>;
  mutate(json['copies'] as List<dynamic>);
  return json;
}

void main() {
  group('基线', () {
    test('合规内容无阻断级问题', () {
      final report = run();
      expect(report.blocking, 0, reason: report.format());
      expect(report.activeCount, 288);
      expect(report.retiredCount, 0);
    });

    test('仅有警告时退出码为 2，strict 下为 1', () {
      final report = run();
      expect(report.warnings, greaterThan(0));
      expect(report.exitCode(strict: false), 2);
      expect(report.exitCode(strict: true), 1);
    });

    test('--only 只输出指定规则', () {
      final report = run(only: 'R10');
      expect(report.findings.every((f) => f.rule == 'R10'), isTrue);
    });
  });

  group('结构与规模', () {
    test('R01 未知字段被阻断', () {
      final json = copyWithMutation((copies) {
        (copies.first as Map)['unexpected'] = 'x';
      });
      expect(hasRule(run(copy: json), 'R01', level: 'BLOCK'), isTrue);
    });

    test('R02 牌数不对被阻断', () {
      final deck = _deck();
      (deck['cards'] as List).removeLast();
      expect(hasRule(run(deck: deck), 'R02', level: 'BLOCK'), isTrue);
    });

    test('R02 类别数量不对被阻断', () {
      final deck = _deck();
      final cards = deck['cards'] as List;
      // 把一张 relation 牌改成 state
      (cards[20] as Map)['category'] = 'state';
      expect(hasRule(run(deck: deck), 'R02', level: 'BLOCK'), isTrue);
    });

    test('R03 缺少某条生效文案被阻断', () {
      final json = copyWithMutation((copies) {
        (copies.first as Map)['status'] = 'retired';
        (copies.first as Map)['retiredAt'] = '2026-12-08';
        (copies.first as Map)['retiredReason'] = 'manual_rewrite';
      });
      expect(hasRule(run(copy: json), 'R03', level: 'BLOCK'), isTrue);
    });

    test('R14 同一 id 出现两个 active 被阻断', () {
      final json = copyWithMutation((copies) {
        final dup = jsonDecode(jsonEncode(copies.first)) as Map;
        copies.add(dup);
      });
      final report = run(copy: json);
      expect(hasRule(report, 'R06', level: 'BLOCK'), isTrue);
    });
  });

  group('文案规则', () {
    test('R04 行动建议重复被阻断', () {
      final json = copyWithMutation((copies) {
        final first = copies.first as Map;
        first['actions'] = ['Same action here.', 'Same action here.', 'Third one.'];
      });
      expect(hasRule(run(copy: json), 'R04', level: 'BLOCK'), isTrue);
    });

    test('R05 id 与字段不一致被阻断', () {
      final json = copyWithMutation((copies) {
        (copies.first as Map)['id'] = 'card1.upright.blunt';
      });
      expect(hasRule(run(copy: json), 'R05', level: 'BLOCK'), isTrue);
    });

    test('R06 文案完全重复被阻断', () {
      final json = copyWithMutation((copies) {
        final text = (copies[0] as Map)['text'];
        (copies[1] as Map)['text'] = text;
      });
      expect(hasRule(run(copy: json), 'R06', level: 'BLOCK'), isTrue);
    });

    test('R07 词数超限被阻断', () {
      final json = copyWithMutation((copies) {
        (copies.first as Map)['text'] =
            '${List.filled(30, 'word').join(' ')} end here now';
      });
      expect(hasRule(run(copy: json), 'R07', level: 'BLOCK'), isTrue);
    });

    test('R08 换行被阻断', () {
      final json = copyWithMutation((copies) {
        (copies.first as Map)['text'] = 'First line here.\nSecond line here.';
      });
      expect(hasRule(run(copy: json), 'R08', level: 'BLOCK'), isTrue);
    });

    test('R09 感叹号被阻断', () {
      final json = copyWithMutation((copies) {
        (copies.first as Map)['text'] = 'This is a loud line!';
      });
      expect(hasRule(run(copy: json), 'R09', level: 'BLOCK'), isTrue);
    });

    test('R10 禁用词被阻断', () {
      final json = copyWithMutation((copies) {
        (copies.first as Map)['text'] = 'This line mentions luck in passing.';
      });
      final report = run(copy: json);
      expect(hasRule(report, 'R10', level: 'BLOCK'), isTrue);
      expect(
        report.findings.any((f) => f.message.contains('(promise)')),
        isTrue,
      );
    });

    test('R13 revision 回退被阻断', () {
      final report = run(
        history: {
          'revisions': {'${_cardId(0)}.upright.blunt': 5},
        },
      );
      expect(hasRule(report, 'R13', level: 'BLOCK'), isTrue);
    });

    test('R15 retired 缺字段被阻断', () {
      final json = copyWithMutation((copies) {
        (copies.first as Map)['status'] = 'retired';
      });
      expect(hasRule(run(copy: json), 'R15', level: 'BLOCK'), isTrue);
    });

    test('R16 supersededBy 指向不存在被阻断', () {
      final json = copyWithMutation((copies) {
        (copies.first as Map)['supersededBy'] = 'nope.upright.blunt';
      });
      expect(hasRule(run(copy: json), 'R16', level: 'BLOCK'), isTrue);
    });

    test('R19 标签数量不足为警告', () {
      final deck = _deck();
      ((deck['cards'] as List).first as Map)['tags'] = ['only-one'];
      expect(hasRule(run(deck: deck), 'R19', level: 'WARN'), isTrue);
    });

    test('R24 占位内容为警告', () {
      final json = copyWithMutation((copies) {
        (copies.first as Map)['notes'] = 'PLACEHOLDER · 待撰写';
      });
      expect(hasRule(run(copy: json), 'R24', level: 'WARN'), isTrue);
    });

    test('R11 第二人称 you 开头豁免（品牌硬约束）', () {
      final json = copyWithMutation((copies) {
        for (var i = 0; i < 11; i++) {
          (copies[i] as Map)['text'] =
              'You have been carrying ${_cardId(i)} for a while now.';
        }
      });
      final report = run(copy: json);
      expect(
        report.findings.any((f) => f.rule == 'R11' && f.message.contains('"you"')),
        isFalse,
        reason: '第二人称是品牌强制用法，不应被判为句式单调',
      );
    });

    test('R11 非第二人称重复开头仍触发', () {
      final json = copyWithMutation((copies) {
        for (var i = 0; i < 11; i++) {
          (copies[i] as Map)['text'] =
              'Never let ${_cardId(i)} decide the whole week.';
        }
      });
      final report = run(copy: json);
      expect(
        report.findings.any((f) => f.rule == 'R11' && f.message.contains('"never"')),
        isTrue,
        reason: '豁免只针对 you，其他开头词仍须去重',
      );
    });
  });

  group('资源、通知与 UI', () {
    test('R17 牌面文件缺失被阻断', () {
      final report = run(skipAssets: false);
      expect(hasRule(report, 'R17', level: 'BLOCK'), isTrue);
    });

    test('R18 牌面路径与 cardId 不一致被阻断', () {
      final deck = _deck();
      ((deck['cards'] as List).first as Map)['art'] =
          'assets/card_art/wrong.webp';
      expect(hasRule(run(deck: deck), 'R18', level: 'BLOCK'), isTrue);
    });

    test('R20 通知命中催促词被阻断', () {
      final notifications = _notifications();
      (notifications['lines'] as List)[0] = 'Keep your streak alive.';
      expect(
        hasRule(run(notifications: notifications), 'R20', level: 'BLOCK'),
        isTrue,
      );
    });

    test('R20 通知命中占卜词被阻断', () {
      final notifications = _notifications();
      (notifications['lines'] as List)[0] = 'Your tarot card is ready.';
      expect(
        hasRule(run(notifications: notifications), 'R20', level: 'BLOCK'),
        isTrue,
      );
    });

    test('R21 UI 字符串命中禁用词被阻断', () {
      final report = run(
        uiDartSource: '''
void main() {
  const label = 'Get your luck today';
  print(label);
}
''',
      );
      expect(hasRule(report, 'R21', level: 'BLOCK'), isTrue);
    });

    test('R21 注释里的禁用词不误报', () {
      final report = run(
        uiDartSource: '''
void main() {
  // this comment mentions tarot and luck
  const label = 'Press and hold';
  print(label);
}
''',
      );
      expect(hasRule(report, 'R21'), isFalse);
    });

    test('R22 付费 SKU 未登记被阻断', () {
      expect(
        hasRule(run(manifestSkus: const []), 'R22', level: 'BLOCK'),
        isTrue,
      );
    });

    test('R22 商品描述含功效暗示被阻断', () {
      final objects = _objects();
      ((objects['objects'] as List)[1] as Map)['description'] =
          'Brings more luck to your day.';
      expect(hasRule(run(objects: objects), 'R22', level: 'BLOCK'), isTrue);
    });
  });

  group('阻断级失败', () {
    test('存在阻断问题时退出码为 1', () {
      final json = copyWithMutation((copies) {
        (copies.first as Map)['text'] = 'This line mentions luck.';
      });
      final report = run(copy: json);
      expect(report.blocking, greaterThan(0));
      expect(report.exitCode(strict: false), 1);
    });
  });
}
