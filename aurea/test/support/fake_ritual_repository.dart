import 'package:aurea/domain/models/draw.dart';
import 'package:aurea/domain/models/enums.dart';
import 'package:aurea/domain/models/profile.dart';
import 'package:aurea/domain/pure/seed.dart';
import 'package:aurea/domain/services/ritual_repository.dart';

/// 内存版仪式仓储，用于状态机单测。
class FakeRitualRepository implements RitualRepository {
  FakeRitualRepository({this.seed = 4242, this.objectId = 'ember'});

  final Map<String, Draw> draws = {};
  int seed;
  String objectId;
  String? birthday;
  String? objectName;
  final Map<String, String> settings = {};
  final Set<String> unlocked = {};

  /// 记录调用，便于断言
  final List<String> calls = [];

  @override
  Future<Draw?> drawForDate(String localDate) async => draws[localDate];

  @override
  Future<List<String>> recentCardIds({
    required String beforeDate,
    int days = 30,
  }) async {
    final sorted = draws.keys.where((d) => d.compareTo(beforeDate) < 0).toList()
      ..sort();
    final recent = sorted.length > days
        ? sorted.sublist(sorted.length - days)
        : sorted;
    return recent.map((d) => draws[d]!.cardId).toList(growable: false);
  }

  @override
  Future<List<Register>> recentRegisters({
    required String beforeDate,
    int days = 2,
  }) async {
    final sorted = draws.keys.where((d) => d.compareTo(beforeDate) < 0).toList()
      ..sort();
    final recent = sorted.length > days
        ? sorted.sublist(sorted.length - days)
        : sorted;
    return recent.map((d) => draws[d]!.register).toList(growable: false);
  }

  @override
  Future<void> saveDraw(Draw draw) async {
    calls.add('saveDraw(${draw.localDate})');
    if (draws.containsKey(draw.localDate)) {
      throw StateError('duplicate local_date: ${draw.localDate}');
    }
    draws[draw.localDate] = draw;
  }

  @override
  Future<void> markKept({
    required String localDate,
    required int keptAtMs,
  }) async {
    calls.add('markKept($localDate)');
    final existing = draws[localDate];
    if (existing != null) {
      draws[localDate] = existing.copyWith(keptAtMs: keptAtMs);
    }
  }

  @override
  Future<void> markShared({
    required String localDate,
    required int sharedAtMs,
  }) async {
    calls.add('markShared($localDate)');
    final existing = draws[localDate];
    if (existing != null) {
      draws[localDate] = existing.copyWith(sharedAtMs: sharedAtMs);
    }
  }

  @override
  Future<void> addReadingDwell({
    required String localDate,
    required int dwellMs,
  }) async {
    calls.add('addReadingDwell($localDate, $dwellMs)');
  }

  @override
  Future<int> profileSeed() async => seed;

  @override
  Future<String> currentObjectId() async => objectId;

  @override
  Future<void> setCurrentObjectId(String objectId) async {
    calls.add('setCurrentObjectId($objectId)');
    this.objectId = objectId;
  }

  @override
  Future<Profile?> profile() async => Profile(
    seed: seed,
    objectId: objectId,
    birthday: birthday,
    objectName: objectName,
  );

  @override
  Future<void> setBirthday(String birthday) async {
    calls.add('setBirthday($birthday)');
    this.birthday = birthday;
    seed = seedFromBirthday(birthday);
  }

  @override
  Future<void> setObjectName(String name) async {
    calls.add('setObjectName($name)');
    objectName = name;
  }

  @override
  Future<String?> settingValue(String key) async => settings[key];

  @override
  Future<void> setSettingValue(String key, String value) async {
    calls.add('setSettingValue($key=$value)');
    settings[key] = value;
  }

  @override
  Future<bool> onboardingCompleted() async =>
      settings['onboarding_completed'] == '1';

  @override
  Future<Set<String>> unlockedSkus() async => Set<String>.from(unlocked);

  @override
  Future<void> addEntitlement({
    required String sku,
    required String transactionId,
    required int purchasedAtMs,
    required String source,
  }) async {
    calls.add('addEntitlement($sku, $source)');
    unlocked.add(sku);
  }

  @override
  Future<void> removeEntitlement(String sku) async {
    calls.add('removeEntitlement($sku)');
    unlocked.remove(sku);
  }

  @override
  Future<void> eraseAll() async {
    calls.add('eraseAll');
    draws.clear();
    settings.clear();
    unlocked.clear();
    birthday = null;
    objectName = null;
  }
}
