import 'enums.dart';

/// 一条文案（`assets/content/copy_en.json` 的一个条目）。
///
/// 字段规格与 A/B 语义见《前端详细设计》§8.2.2。
class CardCopy {
  const CardCopy({
    required this.id,
    required this.cardId,
    required this.orientation,
    required this.register,
    required this.text,
    required this.actions,
    required this.revision,
    required this.isActive,
    required this.firstPublishedAt,
    this.retiredAt,
    this.retiredReason,
    this.supersededBy,
    this.notes,
  });

  /// copyId，格式 `<cardId>.<orientation>.<register>`，发布后永不复用
  final String id;

  final String cardId;
  final Orientation orientation;
  final Register register;

  /// 主文案：4–25 词且 ≤140 字符
  final String text;

  /// 行动建议，固定 3 条
  final List<String> actions;

  /// 该 copyId 的第几次改写，只增不减
  final int revision;

  /// `status == active`
  final bool isActive;

  final String firstPublishedAt;
  final String? retiredAt;
  final String? retiredReason;
  final String? supersededBy;
  final String? notes;

  /// 占位内容标记：文案尚未真正撰写（由 `notes` 中的 PLACEHOLDER 标识）。
  /// 上线前必须为 false，由 `tools/check_content.dart` 的 R24 守卫。
  bool get isPlaceholder =>
      (notes ?? '').toUpperCase().contains('PLACEHOLDER');

  @override
  String toString() => 'CardCopy($id, r$revision)';
}
