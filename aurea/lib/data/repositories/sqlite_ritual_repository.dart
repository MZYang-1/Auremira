import 'dart:math';

import 'package:sqlite3/sqlite3.dart';

import '../../domain/models/draw.dart';
import '../../domain/models/enums.dart';
import '../../domain/models/profile.dart';
import '../../domain/pure/seed.dart';
import '../../domain/services/ritual_repository.dart';
import '../db/app_database.dart';

/// sqlite3 实现的仪式仓储。
///
/// 列顺序在每个查询里显式写死，用 `columnAt(i)` 按下标取值：
/// sqlite3 v3 的 `Row` 是 `Map<String, dynamic>`，下标访问虽可用但会触发
/// `collection_methods_unrelated_type` 告警，`columnAt` 更明确。
class SqliteRitualRepository implements RitualRepository {
  SqliteRitualRepository(this._database, {Random? random})
    : _random = random ?? Random();

  final AppDatabase _database;
  final Random _random;

  Database get _db => _database.db;

  static const int _profileId = 1;
  static const String _defaultObjectId = 'ember';

  static const String _drawColumns =
      'local_date, card_id, orientation, register, copy_id, copy_revision, '
      'content_version, object_id, drawn_at_ms, kept_at_ms, shared_at_ms';

  Draw _toModel(Row row) {
    return Draw(
      localDate: row.columnAt(0) as String,
      cardId: row.columnAt(1) as String,
      orientation:
          Orientation.fromWire(row.columnAt(2) as String) ??
          Orientation.upright,
      register: Register.fromWire(row.columnAt(3) as String) ?? Register.blunt,
      copyId: row.columnAt(4) as String,
      copyRevision: row.columnAt(5) as int,
      contentVersion: row.columnAt(6) as int,
      objectId: row.columnAt(7) as String,
      drawnAtMs: row.columnAt(8) as int,
      keptAtMs: row.columnAt(9) as int?,
      sharedAtMs: row.columnAt(10) as int?,
    );
  }

  @override
  Future<Draw?> drawForDate(String localDate) async {
    final rows = _db.select(
      'SELECT $_drawColumns FROM draws WHERE local_date = ?',
      [localDate],
    );
    if (rows.isEmpty) return null;
    return _toModel(rows.first);
  }

  @override
  Future<List<String>> recentCardIds({
    required String beforeDate,
    int days = 30,
  }) async {
    final rows = _db.select(
      'SELECT card_id FROM draws WHERE local_date < ? '
      'ORDER BY local_date DESC LIMIT ?',
      [beforeDate, days],
    );
    // 转为时间正序
    return rows.reversed
        .map((r) => r.columnAt(0) as String)
        .toList(growable: false);
  }

  @override
  Future<List<Register>> recentRegisters({
    required String beforeDate,
    int days = 2,
  }) async {
    final rows = _db.select(
      'SELECT register FROM draws WHERE local_date < ? '
      'ORDER BY local_date DESC LIMIT ?',
      [beforeDate, days],
    );
    return rows.reversed
        .map((r) => Register.fromWire(r.columnAt(0) as String))
        .whereType<Register>()
        .toList(growable: false);
  }

  @override
  Future<void> saveDraw(Draw draw) async {
    // local_date 的 UNIQUE 约束是"每日一次"的数据库级保证：
    // 重复插入会抛 SqliteException，由调用方处理。
    _db.execute(
      'INSERT INTO draws (local_date, card_id, orientation, register, '
      'copy_id, copy_revision, content_version, object_id, drawn_at_ms, '
      'kept_at_ms, shared_at_ms) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)',
      [
        draw.localDate,
        draw.cardId,
        draw.orientation.name,
        draw.register.name,
        draw.copyId,
        draw.copyRevision,
        draw.contentVersion,
        draw.objectId,
        draw.drawnAtMs,
        draw.keptAtMs,
        draw.sharedAtMs,
      ],
    );
  }

  @override
  Future<void> markKept({
    required String localDate,
    required int keptAtMs,
  }) async {
    _db.execute('UPDATE draws SET kept_at_ms = ? WHERE local_date = ?', [
      keptAtMs,
      localDate,
    ]);
  }

  @override
  Future<void> markShared({
    required String localDate,
    required int sharedAtMs,
  }) async {
    _db.execute('UPDATE draws SET shared_at_ms = ? WHERE local_date = ?', [
      sharedAtMs,
      localDate,
    ]);
  }

  @override
  Future<void> addReadingDwell({
    required String localDate,
    required int dwellMs,
  }) async {
    _db.execute(
      'UPDATE draws SET dwell_ms = dwell_ms + ? WHERE local_date = ?',
      [dwellMs, localDate],
    );
  }

  @override
  Future<int> profileSeed() async {
    final rows = _db.select('SELECT seed FROM profiles WHERE id = ?', [
      _profileId,
    ]);
    if (rows.isNotEmpty) return rows.first.columnAt(0) as int;

    // 首次启动：生成并持久化随机种子（不是每次启动随机）
    final seed = seedFromRandom(_random);
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    _db.execute(
      'INSERT INTO profiles (id, seed, current_object_id, created_at_ms, '
      'updated_at_ms) VALUES (?, ?, ?, ?, ?)',
      [_profileId, seed, _defaultObjectId, nowMs, nowMs],
    );
    return seed;
  }

  @override
  Future<String> currentObjectId() async {
    final rows = _db.select(
      'SELECT current_object_id FROM profiles WHERE id = ?',
      [_profileId],
    );
    if (rows.isEmpty) return _defaultObjectId;
    return rows.first.columnAt(0) as String;
  }

  @override
  Future<void> setCurrentObjectId(String objectId) async {
    // 档案行可能尚未创建（用户还没触发过 profileSeed），先确保存在，
    // 否则 UPDATE 影响 0 行且静默失败——切换灵物看起来"没生效"。
    await profileSeed();
    _db.execute(
      'UPDATE profiles SET current_object_id = ?, updated_at_ms = ? '
      'WHERE id = ?',
      [objectId, DateTime.now().millisecondsSinceEpoch, _profileId],
    );
  }

  // ---- 档案 / onboarding ----

  @override
  Future<Profile?> profile() async {
    // 列顺序显式写死 + columnAt，避免 sqlite3 v3 按名取值漂移
    final rows = _db.select(
      'SELECT seed, current_object_id, birthday, object_name '
      'FROM profiles WHERE id = ?',
      [_profileId],
    );
    if (rows.isEmpty) return null;
    final row = rows.first;
    return Profile(
      seed: row.columnAt(0) as int,
      objectId: row.columnAt(1) as String,
      birthday: row.columnAt(2) as String?,
      objectName: row.columnAt(3) as String?,
    );
  }

  @override
  Future<void> setBirthday(String birthday) async {
    // 生日 → seed 的算法是产品承诺的一部分（发布后永不修改），
    // 只在领域纯函数里算，仓储不自行实现哈希。
    final seed = seedFromBirthday(birthday);
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final existing = _db.select('SELECT id FROM profiles WHERE id = ?', [
      _profileId,
    ]);
    if (existing.isEmpty) {
      _db.execute(
        'INSERT INTO profiles (id, birthday, seed, current_object_id, '
        'created_at_ms, updated_at_ms) VALUES (?, ?, ?, ?, ?, ?)',
        [_profileId, birthday, seed, _defaultObjectId, nowMs, nowMs],
      );
      return;
    }
    _db.execute(
      'UPDATE profiles SET birthday = ?, seed = ?, updated_at_ms = ? '
      'WHERE id = ?',
      [birthday, seed, nowMs, _profileId],
    );
  }

  @override
  Future<void> setObjectName(String name) async {
    await profileSeed(); // 确保行存在
    _db.execute(
      'UPDATE profiles SET object_name = ?, updated_at_ms = ? WHERE id = ?',
      [name, DateTime.now().millisecondsSinceEpoch, _profileId],
    );
  }

  // ---- 设置 ----

  @override
  Future<String?> settingValue(String key) async {
    final rows = _db.select('SELECT value FROM settings WHERE key = ?', [key]);
    if (rows.isEmpty) return null;
    return rows.first.columnAt(0) as String?;
  }

  @override
  Future<void> setSettingValue(String key, String value) async {
    _db.execute(
      'INSERT INTO settings (key, value) VALUES (?, ?) '
      'ON CONFLICT(key) DO UPDATE SET value = excluded.value',
      [key, value],
    );
  }

  @override
  Future<bool> onboardingCompleted() async {
    return await settingValue('onboarding_completed') == '1';
  }

  // ---- 权益 ----

  @override
  Future<Set<String>> unlockedSkus() async {
    final rows = _db.select('SELECT sku FROM entitlements');
    return rows.map((r) => r.columnAt(0) as String).toSet();
  }

  @override
  Future<void> addEntitlement({
    required String sku,
    required String transactionId,
    required int purchasedAtMs,
    required String source,
  }) async {
    _db.execute(
      'INSERT INTO entitlements (sku, transaction_id, purchased_at_ms, source) '
      'VALUES (?, ?, ?, ?) ON CONFLICT(sku) DO UPDATE SET '
      'transaction_id = excluded.transaction_id, '
      'purchased_at_ms = excluded.purchased_at_ms, '
      'source = excluded.source',
      [sku, transactionId, purchasedAtMs, source],
    );
  }

  @override
  Future<void> removeEntitlement(String sku) async {
    _db.execute('DELETE FROM entitlements WHERE sku = ?', [sku]);
  }

  @override
  Future<void> eraseAll() async {
    // 单事务内清空全部 5 张表；顺序无关（无外键）。
    _db.execute('BEGIN TRANSACTION');
    try {
      for (final table in const [
        'profiles',
        'draws',
        'entitlements',
        'settings',
        'copy_stats',
      ]) {
        _db.execute('DELETE FROM $table');
      }
      _db.execute('COMMIT');
    } catch (_) {
      _db.execute('ROLLBACK');
      rethrow;
    }
  }
}
