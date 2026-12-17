/// 数据库 schema 与迁移（前端详细设计 §7）。
///
/// **不用 Drift**：Flutter 3.38.7 固定 `meta 1.17.0`，与 drift_dev 所需的
/// analyzer 冲突，代码生成链在该 SDK 组合下不可用（build_runner AOT 编译失败，
/// 降级 build_runner 又与 drift_dev 互斥）。5 张表的量级用手写 SQL 更可控，
/// 也去掉了 build_runner 这个工具链依赖。
library;

/// 当前 schema 版本。每次变更 +1 并在 [_migrations] 追加一段 SQL。
const int kSchemaVersion = 1;

/// 版本号 → 该版本需要执行的 SQL 列表。
///
/// **上线后改表结构必须走这里**：没有迁移会丢用户数据。
const Map<int, List<String>> _migrations = {
  1: [
    '''
CREATE TABLE IF NOT EXISTS profiles (
  id                 INTEGER PRIMARY KEY,
  birthday           TEXT,
  seed               INTEGER NOT NULL,
  object_name        TEXT,
  current_object_id  TEXT NOT NULL DEFAULT 'ember',
  created_at_ms      INTEGER NOT NULL,
  updated_at_ms      INTEGER NOT NULL
)
''',
    '''
CREATE TABLE IF NOT EXISTS draws (
  id               INTEGER PRIMARY KEY AUTOINCREMENT,
  local_date       TEXT NOT NULL UNIQUE,
  card_id          TEXT NOT NULL,
  orientation      TEXT NOT NULL,
  register         TEXT NOT NULL,
  copy_id          TEXT NOT NULL,
  copy_revision    INTEGER NOT NULL,
  content_version  INTEGER NOT NULL,
  object_id        TEXT NOT NULL,
  drawn_at_ms      INTEGER NOT NULL,
  dwell_ms         INTEGER NOT NULL DEFAULT 0,
  kept_at_ms       INTEGER,
  shared_at_ms     INTEGER
)
''',
    '''
CREATE TABLE IF NOT EXISTS entitlements (
  sku              TEXT PRIMARY KEY,
  transaction_id   TEXT NOT NULL,
  purchased_at_ms  INTEGER NOT NULL,
  source           TEXT NOT NULL
)
''',
    '''
CREATE TABLE IF NOT EXISTS settings (
  key    TEXT PRIMARY KEY,
  value  TEXT NOT NULL
)
''',
    '''
CREATE TABLE IF NOT EXISTS copy_stats (
  copy_id          TEXT NOT NULL,
  local_date       TEXT NOT NULL,
  copy_revision    INTEGER NOT NULL,
  content_version  INTEGER NOT NULL,
  impressions      INTEGER NOT NULL DEFAULT 0,
  shares           INTEGER NOT NULL DEFAULT 0,
  last_shown_at_ms INTEGER,
  PRIMARY KEY (copy_id, local_date)
)
''',
  ],
};

/// 取得某个版本起的迁移脚本（按版本升序）。
List<MapEntry<int, List<String>>> migrationsFrom(int currentVersion) {
  final entries = _migrations.entries.toList()
    ..sort((a, b) => a.key.compareTo(b.key));
  return entries.where((e) => e.key > currentVersion).toList(growable: false);
}
