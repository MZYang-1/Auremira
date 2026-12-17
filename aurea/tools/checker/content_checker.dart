import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'ui_string_scanner.dart';
import 'webp.dart';
import 'wordlists.dart';

/// 内容校验引擎（前端详细设计 §8.4）。
///
/// 纯 Dart，无 Flutter 依赖，CLI 与单测共用。
/// R23（分享卡片 ≤5 行）不在此处，由 widget 测试执行。

class Finding {
  const Finding({
    required this.level,
    required this.rule,
    required this.label,
    required this.message,
    this.subject,
  });

  /// BLOCK | WARN
  final String level;

  /// 例：R10
  final String rule;

  /// 简短标签，例：banned-word
  final String label;

  final String message;

  /// 定位用主体，例：copyId / cardId / 文件路径
  final String? subject;

  Map<String, dynamic> toJson() => {
    'level': level,
    'rule': rule,
    'label': label,
    'subject': subject,
    'message': message,
  };
}

class CheckReport {
  final List<Finding> findings = [];
  int activeCount = 0;
  int retiredCount = 0;

  int get blocking => findings.where((f) => f.level == 'BLOCK').length;
  int get warnings => findings.where((f) => f.level == 'WARN').length;

  /// 退出码：1 阻断；2 仅警告（strict 下为 1）；0 通过
  int exitCode({required bool strict}) {
    if (blocking > 0) return 1;
    if (warnings > 0) return strict ? 1 : 2;
    return 0;
  }

  void add(Finding f) => findings.add(f);

  void sort() {
    findings.sort((a, b) {
      final byRule = a.rule.compareTo(b.rule);
      if (byRule != 0) return byRule;
      return (a.subject ?? '').compareTo(b.subject ?? '');
    });
  }

  String format() {
    final buffer = StringBuffer();
    for (final f in findings) {
      buffer.writeln(
        '${f.level.padRight(5)} ${f.rule.padRight(4)} ${f.label.padRight(14)} '
        '${(f.subject ?? '').padRight(28)} ${f.message}',
      );
    }
    buffer.writeln('-' * 60);
    buffer.writeln(
      '$activeCount active · $retiredCount retired · '
      '$blocking blocking · $warnings warnings',
    );
    return buffer.toString();
  }

  Map<String, dynamic> toJson() => {
    'active': activeCount,
    'retired': retiredCount,
    'blocking': blocking,
    'warnings': warnings,
    'findings': findings.map((f) => f.toJson()).toList(),
  };
}

class _Card {
  _Card({
    required this.id,
    required this.name,
    required this.category,
    required this.art,
    required this.tags,
  });

  final String id;
  final String name;
  final String category;
  final String art;
  final List<String> tags;
}

class _Copy {
  _Copy({
    required this.id,
    required this.cardId,
    required this.orientation,
    required this.register,
    required this.text,
    required this.actions,
    required this.revision,
    required this.status,
    required this.firstPublishedAt,
    this.retiredAt,
    this.retiredReason,
    this.supersededBy,
    this.notes,
  });

  final String id;
  final String cardId;
  final String orientation;
  final String register;
  final String text;
  final List<String> actions;
  final int revision;
  final String status;
  final String firstPublishedAt;
  final String? retiredAt;
  final String? retiredReason;
  final String? supersededBy;
  final String? notes;

  bool get isActive => status == 'active';
  bool get isPlaceholder =>
      (notes ?? '').toUpperCase().contains('PLACEHOLDER');
}

class _Object {
  _Object({
    required this.id,
    required this.name,
    required this.sku,
    required this.unlockType,
    required this.priceTier,
    required this.description,
    required this.sortOrder,
  });

  final String id;
  final String name;
  final String? sku;
  final String unlockType;
  final String priceTier;
  final String description;
  final int sortOrder;
}

class ContentChecker {
  ContentChecker({required this.root, Wordlists? wordlists})
    : wordlists = wordlists ?? Wordlists.load(Directory('${root.path}/tools/wordlists'));

  final Directory root;
  final Wordlists wordlists;

  static const Map<String, int> expectedCategoryCounts = {
    'state': 16,
    'action': 12,
    'relation': 10,
    'shift': 10,
  };

  static const Set<String> orientations = {'upright', 'shadow'};
  static const Set<String> registers = {'blunt', 'hushed', 'bright'};

  static const int cardArtWidth = 780;
  static const int cardArtHeight = 1170;
  static const int cardArtMaxBytes = 120 * 1024;

  CheckReport run({bool strict = false, bool skipAssets = false, String? only}) {
    final report = CheckReport();

    void add(
      String level,
      String rule,
      String label,
      String message, [
      String? subject,
    ]) {
      if (only != null && only != rule) return;
      report.add(
        Finding(
          level: level,
          rule: rule,
          label: label,
          message: message,
          subject: subject,
        ),
      );
    }

    Map<String, dynamic> deckJson;
    Map<String, dynamic> copyJson;
    Map<String, dynamic> objectsJson;
    Map<String, dynamic> notificationsJson;
    try {
      deckJson = _readJson('assets/content/deck.json');
      copyJson = _readJson('assets/content/copy_en.json');
      objectsJson = _readJson('assets/content/objects.json');
      notificationsJson = _readJson('assets/content/notifications_en.json');
    } catch (e) {
      add('BLOCK', 'R01', 'structure', '无法读取内容资产：$e');
      report.sort();
      return report;
    }

    final cards = _parseCards(deckJson, add);
    final copies = _parseCopies(copyJson, add);
    final objects = _parseObjects(objectsJson, add);

    _checkDeck(cards, add);
    _checkCopies(cards, copies, add);
    _checkAssets(cards, add, skipAssets: skipAssets);
    _checkObjects(objects, add);
    _checkNotifications(notificationsJson, add);
    _checkUiStrings(add);
    _checkPlaceholders(copies, add);

    report.activeCount = copies.where((c) => c.isActive).length;
    report.retiredCount = copies.where((c) => !c.isActive).length;
    report.sort();
    return report;
  }

  // ---------------------------------------------------------------- 读取

  Map<String, dynamic> _readJson(String relativePath) {
    final file = File('${root.path}/$relativePath');
    if (!file.existsSync()) {
      throw StateError('文件不存在：$relativePath');
    }
    final decoded = jsonDecode(file.readAsStringSync());
    if (decoded is! Map<String, dynamic>) {
      throw StateError('$relativePath 顶层不是 JSON 对象');
    }
    return decoded;
  }

  // ---------------------------------------------------------------- R01 解析

  List<_Card> _parseCards(
    Map<String, dynamic> json,
    void Function(String, String, String, String, [String?]) add,
  ) {
    final raw = json['cards'];
    if (raw is! List) {
      add('BLOCK', 'R01', 'structure', 'deck.json 缺少 cards 数组');
      return const [];
    }
    final cards = <_Card>[];
    for (final item in raw) {
      if (item is! Map) {
        add('BLOCK', 'R01', 'structure', 'deck.json cards 项不是对象');
        continue;
      }
      final id = '${item['id']}';
      if (!RegExp(r'^[a-z]+$').hasMatch(id)) {
        add('BLOCK', 'R01', 'structure', 'card id 必须匹配 ^[a-z]+\$', id);
      }
      final category = '${item['category']}';
      if (!expectedCategoryCounts.containsKey(category)) {
        add('BLOCK', 'R01', 'structure', '未知 category: $category', id);
      }
      final tagsRaw = item['tags'];
      final tags = tagsRaw is List
          ? tagsRaw.map((e) => '$e').toList(growable: false)
          : const <String>[];
      cards.add(
        _Card(
          id: id,
          name: '${item['name']}',
          category: category,
          art: '${item['art']}',
          tags: tags,
        ),
      );
    }
    return cards;
  }

  List<_Copy> _parseCopies(
    Map<String, dynamic> json,
    void Function(String, String, String, String, [String?]) add,
  ) {
    for (final key in ['contentVersion', 'locale', 'deckVersion', 'generatedAt']) {
      if (json[key] == null) {
        add('BLOCK', 'R01', 'structure', 'copy_en.json 缺少文件级字段 $key');
      }
    }
    if (json['contentVersion'] is! int) {
      add('BLOCK', 'R01', 'structure', 'contentVersion 必须是整数');
    }

    final raw = json['copies'];
    if (raw is! List) {
      add('BLOCK', 'R01', 'structure', 'copy_en.json 缺少 copies 数组');
      return const [];
    }

    final copies = <_Copy>[];
    for (final item in raw) {
      if (item is! Map) {
        add('BLOCK', 'R01', 'structure', 'copies 项不是对象');
        continue;
      }
      final id = '${item['id']}';
      final subject = id;

      for (final key in [
        'id',
        'cardId',
        'orientation',
        'register',
        'text',
        'actions',
        'revision',
        'status',
        'firstPublishedAt',
      ]) {
        if (item[key] == null) {
          add('BLOCK', 'R01', 'structure', '缺少必填字段 $key', subject);
        }
      }

      final orientation = '${item['orientation']}';
      final register = '${item['register']}';
      if (!orientations.contains(orientation)) {
        add('BLOCK', 'R01', 'structure', 'orientation 非法：$orientation', subject);
      }
      if (!registers.contains(register)) {
        add('BLOCK', 'R01', 'structure', 'register 非法：$register', subject);
      }
      final status = '${item['status']}';
      if (status != 'active' && status != 'retired') {
        add('BLOCK', 'R01', 'structure', 'status 非法：$status', subject);
      }
      final revision = item['revision'];
      if (revision is! int || revision < 1) {
        add('BLOCK', 'R01', 'structure', 'revision 必须是不小于 1 的整数', subject);
      }
      final firstPublishedAt = '${item['firstPublishedAt']}';
      if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(firstPublishedAt)) {
        add('BLOCK', 'R01', 'structure', 'firstPublishedAt 必须是 ISO 日期', subject);
      }
      final actionsRaw = item['actions'];
      if (actionsRaw is! List || actionsRaw.length != 3) {
        add('BLOCK', 'R01', 'structure', 'actions 必须是 3 条', subject);
      }

      // 未知字段（Schema additionalProperties: false）
      const allowed = {
        'id',
        'cardId',
        'orientation',
        'register',
        'text',
        'actions',
        'revision',
        'status',
        'retiredAt',
        'retiredReason',
        'supersededBy',
        'firstPublishedAt',
        'notes',
      };
      for (final key in item.keys) {
        if (!allowed.contains(key)) {
          add('BLOCK', 'R01', 'structure', '未知字段：$key', subject);
        }
      }

      copies.add(
        _Copy(
          id: id,
          cardId: '${item['cardId']}',
          orientation: orientation,
          register: register,
          text: '${item['text']}',
          actions: actionsRaw is List
              ? actionsRaw.map((e) => '$e').toList(growable: false)
              : const <String>[],
          revision: revision is int ? revision : 1,
          status: status,
          firstPublishedAt: firstPublishedAt,
          retiredAt: item['retiredAt'] == null ? null : '${item['retiredAt']}',
          retiredReason: item['retiredReason'] == null
              ? null
              : '${item['retiredReason']}',
          supersededBy: item['supersededBy'] == null
              ? null
              : '${item['supersededBy']}',
          notes: item['notes'] == null ? null : '${item['notes']}',
        ),
      );
    }
    return copies;
  }

  List<_Object> _parseObjects(
    Map<String, dynamic> json,
    void Function(String, String, String, String, [String?]) add,
  ) {
    final raw = json['objects'];
    if (raw is! List) {
      add('BLOCK', 'R01', 'structure', 'objects.json 缺少 objects 数组');
      return const [];
    }
    final objects = <_Object>[];
    for (final item in raw) {
      if (item is! Map) {
        add('BLOCK', 'R01', 'structure', 'objects 项不是对象');
        continue;
      }
      final id = '${item['id']}';
      final sku = item['sku'];
      if (sku != null && !RegExp(r'^aurea\.object\.[a-z]+$').hasMatch('$sku')) {
        add('BLOCK', 'R01', 'structure', 'sku 格式非法：$sku', id);
      }
      final unlockType = '${item['unlockType']}';
      if (unlockType != 'free' && unlockType != 'paid') {
        add('BLOCK', 'R01', 'structure', 'unlockType 非法：$unlockType', id);
      }
      final description = '${item['description']}';
      if (description.length > 120) {
        add('BLOCK', 'R01', 'structure', 'description 超过 120 字符', id);
      }
      objects.add(
        _Object(
          id: id,
          name: '${item['name']}',
          sku: sku == null ? null : '$sku',
          unlockType: unlockType,
          priceTier: '${item['priceTier']}',
          description: description,
          sortOrder: item['sortOrder'] is int ? item['sortOrder'] as int : 0,
        ),
      );
    }
    return objects;
  }

  // ---------------------------------------------------------------- R02 牌组

  void _checkDeck(
    List<_Card> cards,
    void Function(String, String, String, String, [String?]) add,
  ) {
    if (cards.length != 48) {
      add('BLOCK', 'R02', 'deck-size', '牌数应为 48，实际 ${cards.length}');
    }
    final counts = <String, int>{};
    for (final c in cards) {
      counts[c.category] = (counts[c.category] ?? 0) + 1;
    }
    expectedCategoryCounts.forEach((category, expected) {
      final actual = counts[category] ?? 0;
      if (actual != expected) {
        add(
          'BLOCK',
          'R02',
          'deck-size',
          '类别 $category 应为 $expected 张，实际 $actual',
        );
      }
    });

    // R19 标签
    final tagFreq = <String, int>{};
    for (final c in cards) {
      if (c.tags.length < 3 || c.tags.length > 5) {
        add('WARN', 'R19', 'tags', 'tags 应为 3–5 个，实际 ${c.tags.length}', c.id);
      }
      for (final t in c.tags) {
        tagFreq[t] = (tagFreq[t] ?? 0) + 1;
      }
    }
    tagFreq.forEach((tag, freq) {
      // 类别名（state/action/relation/shift）是结构性标签，天然高频，不参与上限检查
      if (expectedCategoryCounts.containsKey(tag)) return;
      if (freq > 8) {
        add('WARN', 'R19', 'tags', '标签 "$tag" 出现 $freq 次（上限 8）');
      }
    });
  }

  // ---------------------------------------------------------------- R03–R16 文案

  void _checkCopies(
    List<_Card> cards,
    List<_Copy> copies,
    void Function(String, String, String, String, [String?]) add,
  ) {
    final cardIds = cards.map((c) => c.id).toSet();
    final active = copies.where((c) => c.isActive).toList();

    // R03 覆盖完整性
    if (active.length != 288) {
      add(
        'BLOCK',
        'R03',
        'coverage',
        'active 文案应为 288 条，实际 ${active.length}',
      );
    }
    final covered = <String>{};
    for (final c in active) {
      covered.add('${c.cardId}.${c.orientation}.${c.register}');
    }
    for (final card in cards) {
      for (final o in orientations) {
        for (final r in registers) {
          final key = '${card.id}.$o.$r';
          if (!covered.contains(key)) {
            add('BLOCK', 'R03', 'coverage', '缺少生效文案：$key');
          }
        }
      }
    }

    // R06 唯一性
    final idCount = <String, int>{};
    final textOwner = <String, String>{};
    for (final c in copies) {
      idCount[c.id] = (idCount[c.id] ?? 0) + 1;
      final normalized = c.text.trim().toLowerCase();
      final existing = textOwner[normalized];
      if (existing != null && existing != c.id) {
        add('BLOCK', 'R06', 'duplicate', '文案与 $existing 完全相同', c.id);
      } else {
        textOwner[normalized] = c.id;
      }
    }
    idCount.forEach((id, count) {
      if (count > 1) {
        add('BLOCK', 'R06', 'duplicate', 'copyId 重复出现 $count 次', id);
      }
    });

    // R14 同一 id 只有一个 active（id 唯一时自动满足，此处显式检查）
    final activeIdCount = <String, int>{};
    for (final c in active) {
      activeIdCount[c.id] = (activeIdCount[c.id] ?? 0) + 1;
    }
    activeIdCount.forEach((id, count) {
      if (count > 1) {
        add('BLOCK', 'R14', 'active-dup', '同一 id 有 $count 个 active 条目', id);
      }
    });

    // R13 revision 单调
    final historyFile = File('${root.path}/tools/copy_history.json');
    if (historyFile.existsSync()) {
      try {
        final history = jsonDecode(historyFile.readAsStringSync());
        final revisions = (history as Map)['revisions'] as Map? ?? const {};
        for (final c in copies) {
          final recorded = revisions[c.id];
          if (recorded is int && c.revision < recorded) {
            add(
              'BLOCK',
              'R13',
              'revision',
              'revision ${c.revision} 小于历史记录 $recorded',
              c.id,
            );
          }
        }
      } catch (e) {
        add('BLOCK', 'R13', 'revision', 'copy_history.json 解析失败：$e');
      }
    }

    // R16 supersededBy 可解析
    final allIds = copies.map((c) => c.id).toSet();
    for (final c in copies) {
      final by = c.supersededBy;
      if (by != null && !allIds.contains(by)) {
        add('BLOCK', 'R16', 'superseded', 'supersededBy 指向不存在的 id：$by', c.id);
      }
    }

    // 逐条规则
    for (final c in copies) {
      // R05 id 与字段一致
      final expectedPrefix = '${c.cardId}.${c.orientation}.${c.register}';
      if (c.id != expectedPrefix &&
          !RegExp('^${RegExp.escape(expectedPrefix)}\\.[a-z0-9]+\$')
              .hasMatch(c.id)) {
        add(
          'BLOCK',
          'R05',
          'id-mismatch',
          'id 应为 $expectedPrefix（或其 .<后缀> 变体）',
          c.id,
        );
      }

      if (!cardIds.contains(c.cardId)) {
        add('BLOCK', 'R05', 'id-mismatch', 'cardId 不存在于 deck.json', c.id);
      }

      // R15 retired 完整性
      if (!c.isActive) {
        if (c.retiredAt == null || c.retiredReason == null) {
          add(
            'BLOCK',
            'R15',
            'retired',
            'retired 条目必须带 retiredAt 与 retiredReason',
            c.id,
          );
        }
      }

      // R04 行动建议
      if (c.actions.length != 3) {
        add('BLOCK', 'R04', 'actions', '行动建议必须是 3 条', c.id);
      } else {
        final normalized = c.actions.map((a) => a.trim().toLowerCase()).toList();
        if (normalized.toSet().length != 3) {
          add('BLOCK', 'R04', 'actions', '3 条行动建议必须互不相同', c.id);
        }
        if (normalized.contains(c.text.trim().toLowerCase())) {
          add('BLOCK', 'R04', 'actions', '行动建议不得与主文案相同', c.id);
        }
      }

      // R07 词数
      final textWords = _countWords(c.text);
      if (textWords < 4 || textWords > 25) {
        add(
          'BLOCK',
          'R07',
          'word-count',
          '主文案 $textWords 词（允许 4–25）',
          c.id,
        );
      }
      for (final action in c.actions) {
        final words = _countWords(action);
        if (words < 3 || words > 20) {
          add(
            'BLOCK',
            'R07',
            'word-count',
            '行动建议 $words 词（允许 3–20）',
            c.id,
          );
        }
      }

      // R08 字符数与换行
      if (c.text.length > 140) {
        add('BLOCK', 'R08', 'length', '主文案 ${c.text.length} 字符（上限 140）', c.id);
      }
      if (RegExp(r'[\n\r]').hasMatch(c.text)) {
        add('BLOCK', 'R08', 'length', '主文案不得包含换行（断行由排版引擎负责）', c.id);
      }
      for (final action in c.actions) {
        if (action.length > 90) {
          add('BLOCK', 'R08', 'length', '行动建议 ${action.length} 字符（上限 90）', c.id);
        }
        if (RegExp(r'[\n\r]').hasMatch(action)) {
          add('BLOCK', 'R08', 'length', '行动建议不得包含换行', c.id);
        }
      }

      // R09 标点与字符
      _checkPunctuation(c.text, c.id, '主文案', add);
      for (final action in c.actions) {
        _checkPunctuation(action, c.id, '行动建议', add);
      }

      // R10 禁用词
      for (final match in wordlists.scan(c.text)) {
        add('BLOCK', 'R10', 'banned-word', '$match', c.id);
      }
      for (final action in c.actions) {
        for (final match in wordlists.scan(action)) {
          add('BLOCK', 'R10', 'banned-word', '行动建议命中 $match', c.id);
        }
      }
    }

    // R11 开头词（按类别，取前 10 条比较）
    final byCategory = <String, List<_Copy>>{};
    for (final c in active) {
      final card = cards.where((x) => x.id == c.cardId).firstOrNull;
      if (card == null) continue;
      byCategory.putIfAbsent(card.category, () => []).add(c);
    }
    byCategory.forEach((category, list) {
      list.sort((a, b) => a.id.compareTo(b.id));
      for (var i = 0; i < list.length; i++) {
        final firstWord = _firstWord(list[i].text);
        if (firstWord.isEmpty) continue;
        // 第二人称是品牌硬约束（《文案体系》§4：用 "you"，不用 "we"/"one"），
        // 288 条规模下 "you" 开头必然超过 10 条窗口，不构成句式单调，故豁免。
        if (firstWord == 'you') continue;
        final start = i - 10 < 0 ? 0 : i - 10;
        var used = 0;
        for (var j = start; j < i; j++) {
          if (_firstWord(list[j].text) == firstWord) used++;
        }
        if (used > 0) {
          add(
            'WARN',
            'R11',
            'first-word',
            '开头词 "$firstWord" 在本类别前 10 条中出现 $used 次（$category）',
            list[i].id,
          );
        }
      }

      // R12 句长分布与句型覆盖
      final counts = list.map((c) => _countWords(c.text)).toList();
      final sd = _stdDev(counts);
      if (sd < 3) {
        add(
          'WARN',
          'R12',
          'variety',
          '类别 $category 词数标准差 $sd（要求 ≥3），句式过于单一',
        );
      }
      final types = <String, int>{};
      for (final c in list) {
        final t = _sentenceType(c.text);
        types[t] = (types[t] ?? 0) + 1;
      }
      for (final type in ['statement', 'negation', 'conditional', 'contrast']) {
        if ((types[type] ?? 0) == 0) {
          add('WARN', 'R12', 'variety', '类别 $category 缺少句型：$type');
        }
      }
    });
  }

  void _checkPunctuation(
    String text,
    String subject,
    String what,
    void Function(String, String, String, String, [String?]) add,
  ) {
    if (text.contains('!')) {
      add('BLOCK', 'R09', 'punctuation', '$what 含感叹号（语气廉价）', subject);
    }
    if (RegExp(
      r'[\u{1F300}-\u{1FAFF}\u{2600}-\u{27BF}\u{FE0F}]',
      unicode: true,
    ).hasMatch(text)) {
      add('BLOCK', 'R09', 'punctuation', '$what 含 emoji', subject);
    }
    for (final sentence in text.split(RegExp(r'[.!?]'))) {
      final letters = sentence.replaceAll(RegExp(r'[^A-Za-z]'), '');
      if (letters.length >= 3 && letters == letters.toUpperCase()) {
        add('BLOCK', 'R09', 'punctuation', '$what 含全大写句子', subject);
        break;
      }
    }
  }

  // ---------------------------------------------------------------- R17–R18 牌面

  void _checkAssets(
    List<_Card> cards,
    void Function(String, String, String, String, [String?]) add, {
    required bool skipAssets,
  }) {
    for (final c in cards) {
      final expectedPath = 'assets/card_art/${c.id}.webp';
      if (c.art != expectedPath) {
        add('BLOCK', 'R18', 'art-path', 'art 应为 $expectedPath，实际 ${c.art}', c.id);
      }
      if (skipAssets) continue;

      final file = File('${root.path}/${c.art}');
      if (!file.existsSync()) {
        add('BLOCK', 'R17', 'art-file', '牌面文件不存在：${c.art}', c.id);
        continue;
      }
      final length = file.lengthSync();
      if (length > cardArtMaxBytes) {
        add(
          'BLOCK',
          'R17',
          'art-file',
          '牌面 ${(length / 1024).toStringAsFixed(1)}KB（上限 120KB）',
          c.id,
        );
      }
      final info = readWebpInfo(file);
      if (info == null) {
        add('BLOCK', 'R17', 'art-file', '不是可解析的 WebP 文件', c.id);
        continue;
      }
      if (info.width != cardArtWidth || info.height != cardArtHeight) {
        add(
          'BLOCK',
          'R17',
          'art-file',
          '尺寸 ${info.width}×${info.height}，应为 $cardArtWidth×$cardArtHeight',
          c.id,
        );
      }
    }
  }

  // ---------------------------------------------------------------- R22 灵物

  void _checkObjects(
    List<_Object> objects,
    void Function(String, String, String, String, [String?]) add,
  ) {
    Set<String> manifest = const {};
    final manifestFile = File('${root.path}/tools/sku_manifest.json');
    if (manifestFile.existsSync()) {
      try {
        final decoded = jsonDecode(manifestFile.readAsStringSync());
        final skus = (decoded as Map)['skus'];
        if (skus is List) {
          manifest = skus.map((e) => '$e').toSet();
        }
      } catch (e) {
        add('BLOCK', 'R22', 'sku', 'sku_manifest.json 解析失败：$e');
      }
    } else {
      add('BLOCK', 'R22', 'sku', '缺少 tools/sku_manifest.json');
    }

    for (final o in objects) {
      if (o.unlockType == 'free') {
        if (o.sku != null) {
          add('BLOCK', 'R22', 'sku', '免费灵物不应有 sku', o.id);
        }
      } else {
        if (o.sku == null) {
          add('BLOCK', 'R22', 'sku', '付费灵物必须有 sku', o.id);
        } else if (!manifest.contains(o.sku)) {
          add(
            'BLOCK',
            'R22',
            'sku',
            'sku 未在 sku_manifest.json 中登记（需与 App Store Connect 一致）',
            o.id,
          );
        }
      }
      for (final match in wordlists.scan(o.description)) {
        add('BLOCK', 'R22', 'sku', '商品描述命中禁用词 $match', o.id);
      }
    }
  }

  // ---------------------------------------------------------------- R20 通知

  void _checkNotifications(
    Map<String, dynamic> json,
    void Function(String, String, String, String, [String?]) add,
  ) {
    final raw = json['lines'];
    if (raw is! List) {
      add('BLOCK', 'R20', 'notification', 'notifications_en.json 缺少 lines');
      return;
    }
    if (raw.length < 30) {
      add(
        'WARN',
        'R20',
        'notification',
        '通知文案 ${raw.length} 条，建议至少 30 条以支持轮换',
      );
    }
    for (final line in raw) {
      final text = '$line';
      for (final match in wordlists.scan(text, categories: {'pressure'})) {
        add('BLOCK', 'R20', 'notification', '命中催促词 $match', text);
      }
      for (final match in wordlists.scan(text)) {
        if (match.category == 'pressure') continue;
        add('BLOCK', 'R20', 'notification', '命中禁用词 $match', text);
      }
    }
  }

  // ---------------------------------------------------------------- R21 UI 字符串

  void _checkUiStrings(
    void Function(String, String, String, String, [String?]) add,
  ) {
    final libDir = Directory('${root.path}/lib');
    if (!libDir.existsSync()) return;

    final l10nDir = Directory('${root.path}/lib/l10n');
    final files = <File>[
      ...libDir
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) => f.path.endsWith('.dart')),
      if (l10nDir.existsSync())
        ...l10nDir
            .listSync()
            .whereType<File>()
            .where((f) => f.path.endsWith('.arb')),
    ];

    for (final file in files) {
      final strings = file.path.endsWith('.arb')
          ? _extractArbStrings(file)
          : extractDartStrings(file);
      for (final s in strings) {
        for (final match in wordlists.scan(s.text)) {
          add(
            'BLOCK',
            'R21',
            'ui-word',
            'UI 字符串命中 $match',
            '${s.file}:${s.line}',
          );
        }
      }
    }
  }

  List<UiString> _extractArbStrings(File file) {
    try {
      final decoded = jsonDecode(file.readAsStringSync());
      if (decoded is! Map) return const [];
      final result = <UiString>[];
      decoded.forEach((key, value) {
        if (key.startsWith('@')) return;
        if (value is String) {
          result.add(UiString(file: file.path, line: 0, text: value));
        }
      });
      return result;
    } catch (_) {
      return const [];
    }
  }

  // ---------------------------------------------------------------- R24 占位内容

  void _checkPlaceholders(
    List<_Copy> copies,
    void Function(String, String, String, String, [String?]) add,
  ) {
    final placeholders = copies.where((c) => c.isPlaceholder).toList();
    if (placeholders.isEmpty) return;
    final sample = placeholders.take(5).map((c) => c.id).join(', ');
    add(
      'WARN',
      'R24',
      'placeholder',
      '${placeholders.length} 条文案仍是占位内容（示例：$sample）。'
      '发版前必须清零，`--strict` 会阻断。',
    );
  }

  // ---------------------------------------------------------------- 工具

  static int _countWords(String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return 0;
    return trimmed
        .split(RegExp(r'\s+'))
        .where((w) => RegExp(r'[A-Za-z0-9]').hasMatch(w))
        .length;
  }

  static String _firstWord(String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return '';
    return trimmed.split(RegExp(r'\s+')).first.toLowerCase();
  }

  static double _stdDev(List<int> values) {
    if (values.length < 2) return 0;
    final mean = values.reduce((a, b) => a + b) / values.length;
    var sum = 0.0;
    for (final v in values) {
      sum += (v - mean) * (v - mean);
    }
    return math.sqrt(sum / values.length);
  }

  static String _sentenceType(String text) {
    final lower = text.toLowerCase();
    if (RegExp(r'\b(if|when|unless|until|once)\b').hasMatch(lower)) {
      return 'conditional';
    }
    if (RegExp(r'\b(but|though|although|instead|yet|while)\b').hasMatch(lower)) {
      return 'contrast';
    }
    if (RegExp(r"\b(not|never|no|nothing|neither|without|don't|do not)\b")
        .hasMatch(lower)) {
      return 'negation';
    }
    return 'statement';
  }
}
