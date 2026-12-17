import 'dart:convert';

import '../../domain/models/card.dart';
import '../../domain/models/card_copy.dart';
import '../../domain/models/deck.dart';
import '../../domain/models/enums.dart';
import '../../domain/models/object_spec.dart';

/// 内容资产解析（纯 Dart，无 Flutter 依赖，便于单测）。
///
/// 输入是 `assets/content/*.json` 的解码结果；
/// 字段规格见《前端详细设计》§8.2，语义校验由 `tools/check_content.dart` 负责。
class ContentParseException implements Exception {
  ContentParseException(this.message);

  final String message;

  @override
  String toString() => 'ContentParseException: $message';
}

class ContentBundle {
  const ContentBundle({
    required this.deck,
    required this.objects,
    required this.notificationLines,
  });

  final Deck deck;
  final List<ObjectSpec> objects;
  final List<String> notificationLines;
}

abstract class ContentParser {
  static ContentBundle parse({
    required Map<String, dynamic> deckJson,
    required Map<String, dynamic> copyJson,
    required Map<String, dynamic> objectsJson,
    required Map<String, dynamic> notificationsJson,
  }) {
    return ContentBundle(
      deck: parseDeck(deckJson: deckJson, copyJson: copyJson),
      objects: parseObjects(objectsJson),
      notificationLines: parseNotifications(notificationsJson),
    );
  }

  static Deck parseDeck({
    required Map<String, dynamic> deckJson,
    required Map<String, dynamic> copyJson,
  }) {
    final cardsRaw = deckJson['cards'];
    if (cardsRaw is! List) {
      throw ContentParseException('deck.json 缺少 cards 数组');
    }

    final cards = <Card>[];
    for (final raw in cardsRaw) {
      if (raw is! Map) throw ContentParseException('deck.json cards 项格式错误');
      final category = CardCategory.fromWire('${raw['category']}');
      if (category == null) {
        throw ContentParseException('未知 category: ${raw['category']}');
      }
      cards.add(
        Card(
          id: '${raw['id']}',
          name: '${raw['name']}',
          category: category,
          artPath: '${raw['art']}',
          tags: (raw['tags'] as List? ?? const [])
              .map((e) => '$e')
              .toList(growable: false),
        ),
      );
    }

    final copiesRaw = copyJson['copies'];
    if (copiesRaw is! List) {
      throw ContentParseException('copy_en.json 缺少 copies 数组');
    }

    final copies = <CardCopy>[];
    for (final raw in copiesRaw) {
      if (raw is! Map) throw ContentParseException('copy 条目格式错误');
      final orientation = Orientation.fromWire('${raw['orientation']}');
      final register = Register.fromWire('${raw['register']}');
      if (orientation == null || register == null) {
        throw ContentParseException('copy ${raw['id']} 的朝向或寄存器非法');
      }
      copies.add(
        CardCopy(
          id: '${raw['id']}',
          cardId: '${raw['cardId']}',
          orientation: orientation,
          register: register,
          text: '${raw['text']}',
          actions: (raw['actions'] as List? ?? const [])
              .map((e) => '$e')
              .toList(growable: false),
          revision: (raw['revision'] as num?)?.toInt() ?? 1,
          isActive: '${raw['status']}' == 'active',
          firstPublishedAt: '${raw['firstPublishedAt']}',
          retiredAt: raw['retiredAt'] == null ? null : '${raw['retiredAt']}',
          retiredReason: raw['retiredReason'] == null
              ? null
              : '${raw['retiredReason']}',
          supersededBy: raw['supersededBy'] == null
              ? null
              : '${raw['supersededBy']}',
          notes: raw['notes'] == null ? null : '${raw['notes']}',
        ),
      );
    }

    return Deck(
      deckVersion: (deckJson['version'] as num?)?.toInt() ?? 1,
      contentVersion: (copyJson['contentVersion'] as num?)?.toInt() ?? 1,
      cards: cards,
      copies: copies,
    );
  }

  static List<ObjectSpec> parseObjects(Map<String, dynamic> json) {
    final raw = json['objects'];
    if (raw is! List) throw ContentParseException('objects.json 缺少 objects');
    final result = <ObjectSpec>[];
    for (final item in raw) {
      if (item is! Map) throw ContentParseException('objects 项格式错误');
      final assets = item['assets'] as Map? ?? const {};
      result.add(
        ObjectSpec(
          id: '${item['id']}',
          name: '${item['name']}',
          sku: '${item['sku']}',
          isFree: '${item['unlockType']}' == 'free',
          priceLabel: '${item['priceTier']}',
          sortOrder: (item['sortOrder'] as num?)?.toInt() ?? 0,
          description: '${item['description']}',
          previewAsset: '${assets['preview'] ?? ''}',
        ),
      );
    }
    result.sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
    return result;
  }

  static List<String> parseNotifications(Map<String, dynamic> json) {
    final raw = json['lines'];
    if (raw is! List) {
      throw ContentParseException('notifications_en.json 缺少 lines');
    }
    return raw.map((e) => '$e').toList(growable: false);
  }

  /// 从 JSON 字符串解码
  static Map<String, dynamic> decode(String source) {
    final decoded = jsonDecode(source);
    if (decoded is! Map<String, dynamic>) {
      throw ContentParseException('顶层不是 JSON 对象');
    }
    return decoded;
  }
}
