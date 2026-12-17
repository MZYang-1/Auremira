import 'package:aurea/domain/models/card.dart';
import 'package:aurea/domain/models/card_copy.dart';
import 'package:aurea/domain/models/deck.dart';
import 'package:aurea/domain/models/enums.dart';

/// 测试用牌组：48 张牌 × 2 朝向 × 3 寄存器 = 288 条生效文案。
Deck buildTestDeck({int contentVersion = 1}) {
  final cards = <Card>[];
  final copies = <CardCopy>[];

  for (var i = 0; i < 48; i++) {
    final category = i < 16
        ? CardCategory.state
        : i < 28
        ? CardCategory.action
        : i < 38
        ? CardCategory.relation
        : CardCategory.shift;
    final id = 'card$i';
    cards.add(
      Card(
        id: id,
        name: 'Card $i',
        category: category,
        artPath: 'assets/card_art/$id.webp',
        tags: ['$id-a', '$id-b', '$id-c'],
      ),
    );

    for (final orientation in Orientation.values) {
      for (final register in Register.values) {
        copies.add(
          CardCopy(
            id: '$id.${orientation.name}.${register.name}',
            cardId: id,
            orientation: orientation,
            register: register,
            text: 'Line $i about $id in the ${register.name} voice.',
            actions: [
              'First action for $id ${orientation.name}.',
              'Second action for $id ${orientation.name}.',
              'Third action for $id ${orientation.name}.',
            ],
            revision: 1,
            isActive: true,
            firstPublishedAt: '2026-12-08',
          ),
        );
      }
    }
  }

  return Deck(deckVersion: 1, contentVersion: contentVersion, cards: cards, copies: copies);
}
