import '../models/draw.dart';
import '../models/enums.dart';
import '../models/profile.dart';

/// 仪式所需的持久化能力（前端详细设计 §7）。
///
/// 接口在领域层，实现是 sqlite3（`data/repositories/`）。
/// 测试用内存实现，**不得在领域层直接依赖数据层实现**。
abstract class RitualRepository {
  /// 某本地日期的抽牌记录（每日最多一条）
  Future<Draw?> drawForDate(String localDate);

  /// 最近 [days] 天已抽过的牌 id（时间正序），用于 30 天去重
  Future<List<String>> recentCardIds({
    required String beforeDate,
    int days = 30,
  });

  /// 最近 [days] 天的寄存器（时间正序），用于避免连续三天同一寄存器
  Future<List<Register>> recentRegisters({
    required String beforeDate,
    int days = 2,
  });

  /// 落库。`draws.localDate` 有唯一索引，重复插入会失败 ——
  /// 这是"每日一次"的数据库级保证。
  Future<void> saveDraw(Draw draw);

  Future<void> markKept({required String localDate, required int keptAtMs});

  Future<void> markShared({required String localDate, required int sharedAtMs});

  /// 累加阅读时长（用于文案质量分析）
  Future<void> addReadingDwell({
    required String localDate,
    required int dwellMs,
  });

  // ---- 档案 / onboarding（§7.1、§9 S1–S4）----

  /// 完整档案；档案行不存在时返回 null（onboarding 前）。
  Future<Profile?> profile();

  /// 灵物变体种子（生日哈希或设备随机种子）
  Future<int> profileSeed();

  /// 当前使用的灵物
  Future<String> currentObjectId();

  Future<void> setCurrentObjectId(String objectId);

  /// 写入生日并**同步更新 seed**（`seedFromBirthday`）。
  /// 生日只存本地，永不进埋点。
  Future<void> setBirthday(String birthday);

  /// 用户给灵物起的名字（1–16 字符），可留空。
  Future<void> setObjectName(String name);

  // ---- 设置（§7.3）----

  Future<String?> settingValue(String key);

  Future<void> setSettingValue(String key, String value);

  /// onboarding 是否完成（settings.onboarding_completed == '1'）
  Future<bool> onboardingCompleted();

  // ---- 权益（§7.1 entitlements）----

  /// 已解锁的 SKU 集合。免费灵物不在表里。
  Future<Set<String>> unlockedSkus();

  /// 记录一次购买/恢复。重复 SKU 更新交易号与时间。
  Future<void> addEntitlement({
    required String sku,
    required String transactionId,
    required int purchasedAtMs,
    required String source,
  });

  /// 移除本地权益（退款/撤销）。与对账的"本地多余不删"容错分支不同，
  /// 撤销是 StoreKit 明确给出的权威事件，必须立即生效。
  Future<void> removeEntitlement(String sku);

  /// 清空所有本地数据（设置页 Erase everything）。
  /// 不触碰 StoreKit 侧的购买记录——重装后仍可恢复。
  Future<void> eraseAll();
}
