import 'package:sqlite3/sqlite3.dart';

import 'schema.dart';

/// sqlite3 连接的薄封装：打开、迁移、关闭。
///
/// 不依赖 Flutter，测试可用内存库（`AppDatabase.inMemory()`）。
class AppDatabase {
  AppDatabase._(this.db) {
    _migrate();
  }

  final Database db;

  /// 打开磁盘数据库。[path] 必须是**可被备份的目录**（Documents），
  /// 不能是 Caches —— 这是"无后端 + 换机不丢数据"的唯一依赖。
  factory AppDatabase.open(String path) => AppDatabase._(sqlite3.open(path));

  /// 内存库，用于单测。
  factory AppDatabase.inMemory() => AppDatabase._(sqlite3.open(':memory:'));

  void _migrate() {
    final current = db.select('PRAGMA user_version').first.values.first as int;
    final pending = migrationsFrom(current);
    if (pending.isEmpty) return;

    for (final entry in pending) {
      db.execute('BEGIN');
      try {
        for (final sql in entry.value) {
          db.execute(sql);
        }
        db.execute('PRAGMA user_version = ${entry.key}');
        db.execute('COMMIT');
      } catch (_) {
        db.execute('ROLLBACK');
        rethrow;
      }
    }
  }

  int get schemaVersion =>
      db.select('PRAGMA user_version').first.values.first as int;

  void close() => db.close();
}
