import 'card.dart';
import 'card_copy.dart';
import 'enums.dart';

/// 牌组 + 文案的只读聚合。
class Deck {
  Deck({
    required this.deckVersion,
    required this.contentVersion,
    required this.cards,
    required List<CardCopy> copies,
  }) : _copiesById = {for (final c in copies) c.id: c};

  final int deckVersion;

  /// 文案包版本，每次发版递增；**所有文案类遥测事件必带**（前端详细设计 §8.2.3）
  final int contentVersion;

  final List<Card> cards;

  final Map<String, CardCopy> _copiesById;

  List<CardCopy> get allCopies => _copiesById.values.toList(growable: false);

  List<CardCopy> get activeCopies =>
      _copiesById.values.where((c) => c.isActive).toList(growable: false);

  Card? cardById(String id) {
    for (final c in cards) {
      if (c.id == id) return c;
    }
    return null;
  }

  CardCopy? copyById(String id) => _copiesById[id];

  /// 取某张牌某朝向某寄存器下的**当前生效**文案。
  CardCopy? activeCopyFor({
    required String cardId,
    required Orientation orientation,
    required Register register,
  }) {
    final id = '$cardId.${orientation.name}.${register.name}';
    final copy = _copiesById[id];
    if (copy == null || !copy.isActive) return null;
    return copy;
  }
}
