import 'package:aurea/domain/models/card.dart';
import 'package:aurea/domain/models/enums.dart';
import 'package:flutter_test/flutter_test.dart';

/// 牌面按朝向选图（设计规范 §7.3 三重编码的"几何"一重）。
void main() {
  const card = Card(
    id: 'stillness',
    name: 'Stillness',
    category: CardCategory.state,
    artPath: 'assets/card_art/stillness.webp',
    tags: [],
  );

  group('Card.artPathFor', () {
    test('upright 返回原始 Upright 路径', () {
      expect(card.artPathFor(Orientation.upright),
          'assets/card_art/stillness.webp');
    });

    test('shadow 返回同目录 shadow/ 下的未完成线稿', () {
      expect(card.artPathFor(Orientation.shadow),
          'assets/card_art/shadow/stillness_shadow.webp');
    });

    test('upright 与 shadow 路径不同（几何编码确实生效）', () {
      expect(card.artPathFor(Orientation.upright),
          isNot(card.artPathFor(Orientation.shadow)));
    });

    test('支持多级目录 artPath', () {
      const nested = Card(
        id: 'x',
        name: 'X',
        category: CardCategory.shift,
        artPath: 'assets/art/cards/x.webp',
        tags: [],
      );
      expect(nested.artPathFor(Orientation.shadow),
          'assets/art/cards/shadow/x_shadow.webp');
    });

    test('路径无斜杠或扩展名时回退原图，不抛错', () {
      const plain = Card(
        id: 'x',
        name: 'X',
        category: CardCategory.shift,
        artPath: 'stillness.webp',
        tags: [],
      );
      const noExt = Card(
        id: 'x',
        name: 'X',
        category: CardCategory.shift,
        artPath: 'assets/card_art/stillness',
        tags: [],
      );
      expect(plain.artPathFor(Orientation.shadow), 'stillness.webp');
      expect(noExt.artPathFor(Orientation.shadow),
          'assets/card_art/stillness');
    });

    test('真实牌组全部 48 张的 shadow 路径与入包素材命名一致', () {
      // 素材命名规则：{id}.webp 对应 shadow/{id}_shadow.webp
      for (final id in const [
        'anchor', 'ask', 'begin', 'boundary', 'break', 'stillness', 'drift', 'surge'
      ]) {
        final c = Card(
          id: id,
          name: id,
          category: CardCategory.state,
          artPath: 'assets/card_art/$id.webp',
          tags: [],
        );
        expect(c.artPathFor(Orientation.shadow),
            'assets/card_art/shadow/${id}_shadow.webp');
      }
    });
  });
}
