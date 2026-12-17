/// 用户档案（前端详细设计 §7.1 profiles 表）。
///
/// **生日永不出设备**：只用来生成 [seed]，不上传、不进埋点。
class Profile {
  const Profile({
    required this.seed,
    required this.objectId,
    this.birthday,
    this.objectName,
  });

  /// 灵物变体种子（生日哈希或设备随机，发布后稳定）
  final int seed;

  final String objectId;

  /// 'YYYY-MM-DD' 或 null（跳过生日）
  final String? birthday;

  /// 用户给灵物起的名字，可为 null
  final String? objectName;

  static const String defaultObjectId = 'ember';
}
