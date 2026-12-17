/// 一款灵物的元数据（`assets/content/objects.json`）。
class ObjectSpec {
  const ObjectSpec({
    required this.id,
    required this.name,
    required this.sku,
    required this.isFree,
    required this.priceLabel,
    required this.sortOrder,
    required this.description,
    required this.previewAsset,
  });

  final String id;
  final String name;

  /// App Store 商品 id，格式 `aurea.object.<id>`
  final String sku;

  final bool isFree;

  /// 展示用价格文案，例 `$2.99`。**真实价格以 StoreKit 返回为准**，
  /// 这里只是占位与校验用。
  final String priceLabel;

  final int sortOrder;

  /// 商品描述 —— 只讲视觉与内容，**不得含功效暗示**（PRD §12.2）
  final String description;

  /// 收藏架静态预览图（避免为 8 个灵物同时起 8 个舞台实例）
  final String previewAsset;
}
