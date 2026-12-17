import 'package:aurea/core/clock.dart';
import 'package:aurea/domain/models/enums.dart';
import 'package:aurea/domain/ritual/ritual_controller.dart';
import 'package:aurea/domain/ritual/ritual_state.dart';
import 'package:aurea/platform/haptics.dart';
import 'package:aurea/stage/fake/fake_object_stage_controller.dart';
import 'package:aurea/stage/object_state.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:aurea/app/providers.dart';

import '../support/fake_ritual_repository.dart';
import '../support/test_deck.dart';

/// 轮询直到条件成立，避免写死等待时长
Future<void> waitUntil(
  bool Function() condition, {
  Duration timeout = const Duration(seconds: 5),
}) async {
  final deadline = DateTime.now().add(timeout);
  while (!condition()) {
    if (DateTime.now().isAfter(deadline)) {
      fail('等待条件超时');
    }
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
}

void main() {
  late FakeObjectStageController stage;
  late FakeRitualRepository repo;
  late FixedClock clock;
  late ProviderContainer container;

  RitualState state() => container.read(ritualProvider);
  RitualController controller() => container.read(ritualProvider.notifier);

  setUp(() {
    stage = FakeObjectStageController();
    repo = FakeRitualRepository();
    clock = FixedClock(DateTime(2026, 12, 8, 9));
    container = ProviderContainer(
      overrides: [
        stageProvider.overrideWithValue(stage),
        hapticsProvider.overrideWithValue(const NoopHaptics()),
        ritualRepositoryProvider.overrideWithValue(repo),
        clockProvider.overrideWithValue(clock),
        ritualChargeDurationProvider.overrideWithValue(
          const Duration(milliseconds: 60),
        ),
        readingMinDwellProvider.overrideWithValue(
          const Duration(milliseconds: 60),
        ),
        deckProvider.overrideWith((ref) async => buildTestDeck()),
      ],
    );
    addTearDown(container.dispose);
  });

  group('初始化', () {
    test('首次启动进入休眠，舞台设置灵物', () async {
      await controller().initialize();

      expect(state().phase, RitualPhase.dormant);
      expect(state().objectId, 'ember');
      expect(state().seed, 4242);
      expect(stage.calls, contains('setObject(ember)'));
      expect(stage.state.phase, ObjectPhase.dormant);
    });
  });

  group('完整仪式', () {
    test('长按 → 点亮 → 抽牌 → 揭晓，舞台调用顺序正确', () async {
      await controller().initialize();
      stage.calls.clear();

      await controller().pressStart();
      expect(state().phase, RitualPhase.charging);

      await waitUntil(() => state().phase == RitualPhase.revealed);

      expect(stage.calls, [
        'beginCharge',
        'completeCharge',
        'playBloom',
        'revealed',
      ]);
      expect(state().todayDraw, isNotNull);
      expect(repo.draws.containsKey('2026-12-08'), isTrue);
      expect(stage.state.phase, ObjectPhase.revealed);
    });

    test('中途松手回到休眠', () async {
      await controller().initialize();
      stage.calls.clear();

      await controller().pressStart();
      await Future<void>.delayed(const Duration(milliseconds: 20));
      await controller().pressCancel();

      expect(state().phase, RitualPhase.dormant);
      expect(state().charge, 0);
      expect(stage.calls, containsAllInOrder(['beginCharge', 'cancelCharge']));
      expect(repo.draws, isEmpty);
    });

    test('读完再收下：进入 kept、落库并记录 dwell', () async {
      await controller().initialize();
      await controller().pressStart();
      await waitUntil(() => state().phase == RitualPhase.revealed);

      await controller().readingStarted();
      expect(state().phase, RitualPhase.reading);
      expect(state().readingStartedAtMs, isNotNull);

      await controller().completeReading();
      expect(state().phase, RitualPhase.revealed);
      expect(state().readingCompleted, isTrue);

      clock.advance(const Duration(seconds: 8));
      await controller().keepCard();

      expect(state().phase, RitualPhase.kept);
      expect(state().todayDraw!.isKept, isTrue);
      expect(repo.calls, contains('markKept(2026-12-08)'));
      // dwell = 主文案开始显示 → 点击 Keep
      expect(repo.calls, contains('addReadingDwell(2026-12-08, 8000)'));
    });

    test('未读完时收下被忽略（阅读闸门）', () async {
      await controller().initialize();
      await controller().pressStart();
      await waitUntil(() => state().phase == RitualPhase.revealed);

      await controller().keepCard();

      expect(state().phase, RitualPhase.revealed);
      expect(state().todayDraw!.isKept, isFalse);
      expect(repo.calls, isNot(contains('markKept(2026-12-08)')));
    });

    test('阅读中（未完成）收下被忽略', () async {
      await controller().initialize();
      await controller().pressStart();
      await waitUntil(() => state().phase == RitualPhase.revealed);

      await controller().readingStarted();
      await controller().keepCard();

      expect(state().phase, RitualPhase.reading);
      expect(repo.calls, isNot(contains('markKept(2026-12-08)')));
    });

    test('点击加速不绕过最短停留：过早上报会被推迟到满足为止', () async {
      await controller().initialize();
      await controller().pressStart();
      await waitUntil(() => state().phase == RitualPhase.revealed);

      await controller().readingStarted();
      // 立刻上报"全部行已浮现"（等价于用户点击加速）
      final pending = controller().completeReading();
      expect(state().readingCompleted, isFalse);

      await pending;
      expect(state().readingCompleted, isTrue);
      expect(state().phase, RitualPhase.revealed);
    });

    test('阅读完成后重复开始阅读被忽略', () async {
      await controller().initialize();
      await controller().pressStart();
      await waitUntil(() => state().phase == RitualPhase.revealed);

      await controller().readingStarted();
      await controller().completeReading();
      final startedAt = state().readingStartedAtMs;

      await controller().readingStarted();

      expect(state().phase, RitualPhase.revealed);
      expect(state().readingStartedAtMs, startedAt);
    });
  });

  group('非法迁移', () {
    test('已点亮后再次长按被忽略', () async {
      await controller().initialize();
      await controller().pressStart();
      await waitUntil(() => state().phase == RitualPhase.revealed);
      await controller().readingStarted();
      await controller().completeReading();
      await controller().keepCard();
      stage.calls.clear();

      await controller().pressStart();

      expect(state().phase, RitualPhase.kept);
      expect(stage.calls, isEmpty);
    });

    test('重复收下被忽略', () async {
      await controller().initialize();
      await controller().pressStart();
      await waitUntil(() => state().phase == RitualPhase.revealed);
      await controller().readingStarted();
      await controller().completeReading();
      await controller().keepCard();
      repo.calls.clear();

      await controller().keepCard();

      expect(repo.calls, isEmpty);
      expect(state().phase, RitualPhase.kept);
    });

    test('未抽牌时收下被忽略', () async {
      await controller().initialize();
      await controller().keepCard();
      expect(state().phase, RitualPhase.dormant);
      expect(repo.calls, isEmpty);
    });

    test('未开始蓄力时取消被忽略', () async {
      await controller().initialize();
      stage.calls.clear();
      await controller().pressCancel();
      expect(stage.calls, isEmpty);
      expect(state().phase, RitualPhase.dormant);
    });
  });

  group('跨日', () {
    test('次日重置为休眠，舞台 reset', () async {
      await controller().initialize();
      await controller().pressStart();
      await waitUntil(() => state().phase == RitualPhase.revealed);
      await controller().readingStarted();
      await controller().completeReading();
      await controller().keepCard();
      stage.calls.clear();

      clock.setNow(DateTime(2026, 12, 9, 8));
      await controller().refreshForNewDay();

      expect(state().phase, RitualPhase.dormant);
      expect(state().todayDraw, isNull);
      expect(state().readingStartedAtMs, isNull);
      expect(state().readingCompleted, isFalse);
      expect(stage.calls, contains('reset'));
    });

    test('同一天不重置', () async {
      await controller().initialize();
      await controller().pressStart();
      await waitUntil(() => state().phase == RitualPhase.revealed);
      stage.calls.clear();

      clock.setNow(DateTime(2026, 12, 8, 23, 59));
      await controller().refreshForNewDay();

      expect(state().phase, RitualPhase.revealed);
      expect(stage.calls, isEmpty);
    });

    test('时钟回拨不重置（防刷牌）', () async {
      await controller().initialize();
      await controller().pressStart();
      await waitUntil(() => state().phase == RitualPhase.revealed);

      clock.setNow(DateTime(2026, 12, 7, 8));
      await controller().refreshForNewDay();

      expect(state().phase, RitualPhase.revealed);
    });
  });

  group('恢复', () {
    test('重开 App 恢复今日牌，不重新抽', () async {
      await controller().initialize();
      await controller().pressStart();
      await waitUntil(() => state().phase == RitualPhase.revealed);
      final firstDraw = state().todayDraw!;

      // 模拟重开：新建容器与舞台，但仓储保留
      final stage2 = FakeObjectStageController();
      final container2 = ProviderContainer(
        overrides: [
          stageProvider.overrideWithValue(stage2),
          hapticsProvider.overrideWithValue(const NoopHaptics()),
          ritualRepositoryProvider.overrideWithValue(repo),
          clockProvider.overrideWithValue(clock),
          ritualChargeDurationProvider.overrideWithValue(
            const Duration(milliseconds: 60),
          ),
          deckProvider.overrideWith((ref) async => buildTestDeck()),
        ],
      );
      addTearDown(container2.dispose);

      await container2.read(ritualProvider.notifier).initialize();

      final restored = container2.read(ritualProvider);
      expect(restored.phase, RitualPhase.revealed);
      expect(restored.todayDraw!.copyId, firstDraw.copyId);
      expect(stage2.state.phase, ObjectPhase.lit);
      // 恢复后不要求重读一遍：文案是确定的，直接可收下
      expect(restored.readingCompleted, isTrue);
      expect(restored.readingStartedAtMs, isNull);

      await container2.read(ritualProvider.notifier).keepCard();
      expect(container2.read(ritualProvider).phase, RitualPhase.kept);
      // dwell 无法还原，不应写入
      expect(
        repo.calls.where((c) => c.startsWith('addReadingDwell')),
        isEmpty,
      );
    });

    test('已收下的牌恢复为 kept', () async {
      await controller().initialize();
      await controller().pressStart();
      await waitUntil(() => state().phase == RitualPhase.revealed);
      await controller().readingStarted();
      await controller().completeReading();
      await controller().keepCard();

      final stage2 = FakeObjectStageController();
      final container2 = ProviderContainer(
        overrides: [
          stageProvider.overrideWithValue(stage2),
          hapticsProvider.overrideWithValue(const NoopHaptics()),
          ritualRepositoryProvider.overrideWithValue(repo),
          clockProvider.overrideWithValue(clock),
          ritualChargeDurationProvider.overrideWithValue(
            const Duration(milliseconds: 60),
          ),
          deckProvider.overrideWith((ref) async => buildTestDeck()),
        ],
      );
      addTearDown(container2.dispose);

      await container2.read(ritualProvider.notifier).initialize();
      expect(container2.read(ritualProvider).phase, RitualPhase.kept);
    });
  });

  group('灵物切换', () {
    test('切换灵物同步仓储与舞台', () async {
      await controller().initialize();
      await controller().switchObject('tide');

      expect(state().objectId, 'tide');
      expect(repo.objectId, 'tide');
      expect(stage.calls, contains('setObject(tide)'));
    });

    test('切换到同一灵物是空操作', () async {
      await controller().initialize();
      stage.calls.clear();
      await controller().switchObject('ember');
      expect(stage.calls, isEmpty);
    });
  });

  group('朝向与寄存器', () {
    test('抽牌结果的朝向与寄存器来自牌组定义', () async {
      await controller().initialize();
      await controller().pressStart();
      await waitUntil(() => state().phase == RitualPhase.revealed);

      final draw = state().todayDraw!;
      expect(Orientation.values, contains(draw.orientation));
      expect(Register.values, contains(draw.register));
    });
  });
}
