import 'enums.dart';

/// 一次抽牌结果。落库到 `draws` 表（前端详细设计 §7.1）。
class Draw {
  const Draw({
    required this.localDate,
    required this.cardId,
    required this.orientation,
    required this.register,
    required this.copyId,
    required this.copyRevision,
    required this.contentVersion,
    required this.objectId,
    required this.drawnAtMs,
    this.keptAtMs,
    this.sharedAtMs,
  });

  /// 用户本地日期 `YYYY-MM-DD`，数据库唯一索引，保证每日一次
  final String localDate;

  final String cardId;
  final Orientation orientation;
  final Register register;

  /// A/B 主键
  final String copyId;

  /// 该文案改写次数 —— 遥测聚合必须带上，否则改写前后数据会混在一起
  final int copyRevision;

  /// 文案包版本
  final int contentVersion;

  /// 抽牌时使用的灵物
  final String objectId;

  final int drawnAtMs;

  /// 用户点"收下"的时间；null 表示尚未收下
  final int? keptAtMs;

  /// 成功生成分享卡片的时间；null 表示未分享
  final int? sharedAtMs;

  bool get isKept => keptAtMs != null;

  Draw copyWith({int? keptAtMs, int? sharedAtMs}) {
    return Draw(
      localDate: localDate,
      cardId: cardId,
      orientation: orientation,
      register: register,
      copyId: copyId,
      copyRevision: copyRevision,
      contentVersion: contentVersion,
      objectId: objectId,
      drawnAtMs: drawnAtMs,
      keptAtMs: keptAtMs ?? this.keptAtMs,
      sharedAtMs: sharedAtMs ?? this.sharedAtMs,
    );
  }

  @override
  String toString() => 'Draw($localDate, $copyId, r$copyRevision)';
}
