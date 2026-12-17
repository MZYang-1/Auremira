import 'enums.dart';

/// 一张牌的结构元数据（`assets/content/deck.json`）。
class Card {
  const Card({
    required this.id,
    required this.name,
    required this.category,
    required this.artPath,
    required this.tags,
  });

  final String id;
  final String name;
  final CardCategory category;

  /// 牌面资源路径（Upright），例：`assets/card_art/stillness.webp`
  final String artPath;

  final List<String> tags;

  /// 按朝向返回牌面资源路径——选图逻辑的唯一实现。
  ///
  /// - `upright` → 原 [artPath]
  /// - `shadow` → 同目录 `shadow/` 下的未完成线稿，例：
  ///   `assets/card_art/stillness.webp` → `assets/card_art/shadow/stillness_shadow.webp`
  ///
  /// Shadow 必须显示"同一符号的未完成版"而非 Upright 图，否则三重编码
  /// （色调 + 几何 + 文字标签）里的"几何"这一重失效（设计规范 §7.3）。
  /// 路径异常时回退原图，不抛错；调用方的 errorBuilder 会再兜一层。
  String artPathFor(Orientation orientation) {
    if (orientation == Orientation.upright) return artPath;
    final slash = artPath.lastIndexOf('/');
    final dot = artPath.lastIndexOf('.');
    if (slash < 0 || dot <= slash + 1) return artPath;
    final dir = artPath.substring(0, slash);
    final name = artPath.substring(slash + 1, dot);
    return '$dir/shadow/${name}_shadow.webp';
  }

  @override
  String toString() => 'Card($id)';
}
