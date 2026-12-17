import 'dart:math';

import 'package:aurea/data/db/app_database.dart';
import 'package:aurea/data/db/schema.dart';
import 'package:aurea/data/repositories/sqlite_ritual_repository.dart';
import 'package:aurea/domain/models/draw.dart';
import 'package:aurea/domain/models/enums.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';

Draw drawOn(String date, {String cardId = 'stillness'}) => Draw(
  localDate: date,
  cardId: cardId,
  orientation: Orientation.upright,
  register: Register.blunt,
  copyId: '$cardId.upright.blunt',
  copyRevision: 1,
  contentVersion: 1,
  objectId: 'ember',
  drawnAtMs: 1700000000000,
);

void main() {
  late AppDatabase db;
  late SqliteRitualRepository repo;

  setUp(() {
    db = AppDatabase.inMemory();
    repo = SqliteRitualRepository(db, random: Random(1));
  });

  tearDown(() => db.close());

  test('迁移后 schema 版本正确', () {
    expect(db.schemaVersion, kSchemaVersion);
  });

  group('档案', () {
    test('profileSeed 首次生成后保持稳定', () async {
      final first = await repo.profileSeed();
      final second = await repo.profileSeed();
      expect(second, first);
      expect(first, greaterThanOrEqualTo(0));
    });

    test('默认灵物为 ember，可切换', () async {
      expect(await repo.currentObjectId(), 'ember');
      await repo.setCurrentObjectId('tide');
      expect(await repo.currentObjectId(), 'tide');
    });

    test('写入生日同步更新 seed，且 profile 可读回', () async {
      expect(await repo.profile(), isNull);
      await repo.setBirthday('1996-06-15');

      final profile = await repo.profile();
      expect(profile, isNotNull);
      expect(profile!.birthday, '1996-06-15');
      expect(profile.seed, 1856408136); // 锁定的哈希基准值
      expect(await repo.profileSeed(), 1856408136);
      await repo.setObjectName('Little star');
      expect((await repo.profile())!.objectName, 'Little star');
    });

    test('onboarding 完成标记与设置读写', () async {
      expect(await repo.onboardingCompleted(), isFalse);
      expect(await repo.settingValue('notification_time'), isNull);
      await repo.setSettingValue('notification_time', '08:30');
      expect(await repo.settingValue('notification_time'), '08:30');
      await repo.setSettingValue('notification_time', '09:00');
      expect(await repo.settingValue('notification_time'), '09:00');
      await repo.setSettingValue('onboarding_completed', '1');
      expect(await repo.onboardingCompleted(), isTrue);
    });

    test('权益 upsert：重复 SKU 覆盖交易号', () async {
      expect(await repo.unlockedSkus(), isEmpty);
      await repo.addEntitlement(
        sku: 'aurea.object.tide',
        transactionId: 'tx-1',
        purchasedAtMs: 100,
        source: 'purchase',
      );
      await repo.addEntitlement(
        sku: 'aurea.object.tide',
        transactionId: 'tx-2',
        purchasedAtMs: 200,
        source: 'restore',
      );
      expect(await repo.unlockedSkus(), {'aurea.object.tide'});

      final rows = db.db.select(
        'SELECT transaction_id, source FROM entitlements WHERE sku = ?',
        ['aurea.object.tide'],
      );
      expect(rows.first.columnAt(0), 'tx-2');
      expect(rows.first.columnAt(1), 'restore');
    });
  });

  group('抽牌记录', () {
    test('保存后可按日期读回', () async {
      final draw = drawOn('2026-12-08');
      await repo.saveDraw(draw);

      final loaded = await repo.drawForDate('2026-12-08');
      expect(loaded, isNotNull);
      expect(loaded!.cardId, 'stillness');
      expect(loaded.orientation, Orientation.upright);
      expect(loaded.register, Register.blunt);
      expect(loaded.copyId, 'stillness.upright.blunt');
      expect(loaded.isKept, isFalse);
    });

    test('不存在的日期返回 null', () async {
      expect(await repo.drawForDate('2026-12-09'), isNull);
    });

    test('同一日期重复插入被 UNIQUE 约束拒绝', () async {
      await repo.saveDraw(drawOn('2026-12-08'));
      expect(
        () => repo.saveDraw(drawOn('2026-12-08', cardId: 'drift')),
        throwsA(isA<SqliteException>()),
      );
    });

    test('recentCardIds 按时间正序且排除当天', () async {
      await repo.saveDraw(drawOn('2026-12-05', cardId: 'a'));
      await repo.saveDraw(drawOn('2026-12-06', cardId: 'b'));
      await repo.saveDraw(drawOn('2026-12-07', cardId: 'c'));
      await repo.saveDraw(drawOn('2026-12-08', cardId: 'd'));

      final recent = await repo.recentCardIds(beforeDate: '2026-12-08');
      expect(recent, ['a', 'b', 'c']);
    });

    test('recentCardIds 受天数限制', () async {
      for (var d = 1; d <= 10; d++) {
        await repo.saveDraw(
          drawOn('2026-12-${d.toString().padLeft(2, '0')}', cardId: 'c$d'),
        );
      }
      final recent = await repo.recentCardIds(
        beforeDate: '2026-12-11',
        days: 3,
      );
      expect(recent, ['c8', 'c9', 'c10']);
    });

    test('recentRegisters 按时间正序', () async {
      await repo.saveDraw(drawOn('2026-12-06'));
      await repo.saveDraw(drawOn('2026-12-07'));

      final recent = await repo.recentRegisters(beforeDate: '2026-12-08');
      expect(recent, [Register.blunt, Register.blunt]);
    });

    test('markKept / markShared / addReadingDwell', () async {
      await repo.saveDraw(drawOn('2026-12-08'));

      await repo.markKept(localDate: '2026-12-08', keptAtMs: 111);
      await repo.markShared(localDate: '2026-12-08', sharedAtMs: 222);
      await repo.addReadingDwell(localDate: '2026-12-08', dwellMs: 5000);
      await repo.addReadingDwell(localDate: '2026-12-08', dwellMs: 3000);

      final loaded = await repo.drawForDate('2026-12-08');
      expect(loaded!.keptAtMs, 111);
      expect(loaded.sharedAtMs, 222);
      expect(loaded.isKept, isTrue);

      final row = db.db.select(
        'SELECT dwell_ms FROM draws WHERE local_date = ?',
        ['2026-12-08'],
      );
      expect(row.first.columnAt(0), 8000);
    });
  });
}
