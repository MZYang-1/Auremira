import 'package:flutter/services.dart';

import '../../domain/models/deck.dart';
import 'content_parser.dart';

/// 从 assets 加载内容资产。
///
/// 加载失败属阻断级错误：无法抽牌，UI 应提示更新 App（前端详细设计 §18）。
class ContentRepository {
  const ContentRepository({this.assetBundle});

  final AssetBundle? assetBundle;

  static const String _deckPath = 'assets/content/deck.json';
  static const String _copyPath = 'assets/content/copy_en.json';
  static const String _objectsPath = 'assets/content/objects.json';
  static const String _notificationsPath =
      'assets/content/notifications_en.json';

  Future<ContentBundle> loadBundle() async {
    final bundle = assetBundle ?? rootBundle;
    final results = await Future.wait([
      bundle.loadString(_deckPath),
      bundle.loadString(_copyPath),
      bundle.loadString(_objectsPath),
      bundle.loadString(_notificationsPath),
    ]);
    return ContentParser.parse(
      deckJson: ContentParser.decode(results[0]),
      copyJson: ContentParser.decode(results[1]),
      objectsJson: ContentParser.decode(results[2]),
      notificationsJson: ContentParser.decode(results[3]),
    );
  }

  Future<Deck> loadDeck() async => (await loadBundle()).deck;
}
