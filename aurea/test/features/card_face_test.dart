import 'package:aurea/domain/models/card.dart';
import 'package:aurea/domain/models/enums.dart';
import 'package:aurea/features/reading/card_face.dart';
import 'package:flutter/material.dart' hide Card, Orientation;
import 'package:flutter_test/flutter_test.dart';

/// 牌面组件按朝向加载不同美术素材（设计规范 §7.3 三重编码）。
void main() {
  const card = Card(
    id: 'stillness',
    name: 'Stillness',
    category: CardCategory.state,
    artPath: 'assets/card_art/stillness.webp',
    tags: [],
  );

  /// 从渲染树里读出 Image.asset 实际请求的路径。
  /// 素材缺失会走 errorBuilder（CustomPaint），此时返回 null。
  String? findAssetName(WidgetTester tester) {
    final images = find.byType(Image, skipOffstage: false);
    for (var i = 0; i < images.evaluate().length; i++) {
      final image = tester.widget<Image>(images.at(i));
      final provider = image.image;
      if (provider is AssetImage) return provider.assetName;
    }
    return null;
  }

  testWidgets('upright 朝向加载 Upright 美术牌面', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: CardFace(card: card, orientation: Orientation.upright),
    ));
    expect(findAssetName(tester), 'assets/card_art/stillness.webp');
  });

  testWidgets('shadow 朝向加载 Shadow 未完成线稿（不是 Upright 图）',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: CardFace(card: card, orientation: Orientation.shadow),
    ));
    expect(findAssetName(tester),
        'assets/card_art/shadow/stillness_shadow.webp');
  });
}
