import 'dart:typed_data';

import 'package:aurea/app/providers.dart';
import 'package:aurea/core/clock.dart';
import 'package:aurea/domain/models/card.dart';
import 'package:aurea/domain/models/card_copy.dart';
import 'package:aurea/domain/models/deck.dart';
import 'package:aurea/domain/models/draw.dart';
import 'package:aurea/domain/models/enums.dart';
import 'package:aurea/features/share/share_card_composer.dart';
import 'package:aurea/features/share/share_provider.dart';
import 'package:aurea/platform/analytics.dart';
import 'package:aurea/stage/fake/fake_object_stage_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_ritual_repository.dart';

/// shareProvider 测试（前端详细设计 §9 S7 / §17 埋点口径）。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const shortText =
      'Nothing is wrong. You are just early. Stop treating the quiet like a warning.';

  Draw buildDraw({int? sharedAtMs}) => Draw(
    localDate: '2026-12-08',
    cardId: 'stillness',
    orientation: Orientation.upright,
    register: Register.blunt,
    copyId: 'stillness.upright.blunt',
    copyRevision: 2,
    contentVersion: 3,
    objectId: 'ember',
    drawnAtMs: 0,
    sharedAtMs: sharedAtMs,
  );

  Deck buildDeck() => Deck(
    deckVersion: 1,
    contentVersion: 3,
    cards: const [
      Card(
        id: 'stillness',
        name: 'Stillness',
        category: CardCategory.state,
        artPath: 'assets/card_art/stillness.webp',
        tags: [],
      ),
    ],
    copies: [
      CardCopy(
        id: 'stillness.upright.blunt',
        cardId: 'stillness',
        orientation: Orientation.upright,
        register: Register.blunt,
        text: shortText,
        actions: const [],
        revision: 2,
        isActive: true,
        firstPublishedAt: '2026-12-08',
      ),
    ],
  );

  late FakeRitualRepository repo;
  late RecordingAnalytics analytics;
  late ProviderContainer container;

  setUp(() {
    repo = FakeRitualRepository();
    analytics = RecordingAnalytics();
    final draw = buildDraw();
    repo.draws['2026-12-08'] = draw;
    container = ProviderContainer(
      overrides: [
        ritualRepositoryProvider.overrideWithValue(repo),
        clockProvider.overrideWithValue(FixedClock(DateTime(2026, 12, 8, 9))),
        stageProvider.overrideWithValue(FakeObjectStageController()),
        deckProvider.overrideWith((ref) async => buildDeck()),
        analyticsProvider.overrideWithValue(analytics),
      ],
    );
    addTearDown(container.dispose);
  });

  /// 把仪式状态机设为已有今日抽牌、已读完（分享入口可用前提）。
  Future<void> seedRitualState() async {
    await container.read(ritualProvider.notifier).initialize();
  }

  test('合成成功 → ready 状态 + markShared + share_created 埋点含 A/B 聚合键',
      () async {
    final pngBytes = Uint8List.fromList([137, 80, 78, 71]);
    // 用一个返回固定字节的假合成器隔离 Canvas，专注验证 provider 编排
    final fakeComposer = _StubComposer(pngBytes);
    container = ProviderContainer(
      overrides: [
        ritualRepositoryProvider.overrideWithValue(repo),
        clockProvider.overrideWithValue(FixedClock(DateTime(2026, 12, 8, 9))),
        stageProvider.overrideWithValue(FakeObjectStageController()),
        deckProvider.overrideWith((ref) async => buildDeck()),
        analyticsProvider.overrideWithValue(analytics),
        shareCardComposerProvider.overrideWithValue(fakeComposer),
      ],
    );
    addTearDown(container.dispose);
    await seedRitualState();

    await container.read(shareCardProvider.notifier).compose();

    final state = container.read(shareCardProvider);
    expect(state.status, ShareStatus.ready);
    expect(state.png, pngBytes);
    expect(repo.calls, contains('markShared(2026-12-08)'));

    final created = analytics.events.where((e) => e.event == 'share_created');
    expect(created, hasLength(1));
    final props = created.first.properties;
    expect(props['copy_id'], 'stillness.upright.blunt');
    expect(props['copy_revision'], 2);
    expect(props['content_version'], 3);
    expect(props['object_id'], 'ember');
    expect(props['is_first_view_today'], isTrue);
    // 生日/灵物名/完整日期绝不上报
    expect(props.containsKey('birthday'), isFalse);
    expect(props.containsKey('object_name'), isFalse);
    expect(props.containsKey('local_date'), isFalse);
  });

  test('已分享过的牌 is_first_view_today=false（分享率只计首次）', () async {
    repo.draws['2026-12-08'] = buildDraw(sharedAtMs: 111);
    final fakeComposer = _StubComposer(Uint8List.fromList([1, 2, 3]));
    final c = ProviderContainer(
      overrides: [
        ritualRepositoryProvider.overrideWithValue(repo),
        clockProvider.overrideWithValue(FixedClock(DateTime(2026, 12, 8, 9))),
        stageProvider.overrideWithValue(FakeObjectStageController()),
        deckProvider.overrideWith((ref) async => buildDeck()),
        analyticsProvider.overrideWithValue(analytics),
        shareCardComposerProvider.overrideWithValue(fakeComposer),
      ],
    );
    addTearDown(c.dispose);
    await c.read(ritualProvider.notifier).initialize();

    await c.read(shareCardProvider.notifier).compose();

    final created = analytics.events.firstWhere((e) => e.event == 'share_created');
    expect(created.properties['is_first_view_today'], isFalse);
  });

  test('今日无抽牌 → failure 状态，不落库不上报', () async {
    repo.draws.clear();
    final fakeComposer = _StubComposer(Uint8List.fromList([1]));
    final c = ProviderContainer(
      overrides: [
        ritualRepositoryProvider.overrideWithValue(repo),
        clockProvider.overrideWithValue(FixedClock(DateTime(2026, 12, 8, 9))),
        stageProvider.overrideWithValue(FakeObjectStageController()),
        deckProvider.overrideWith((ref) async => buildDeck()),
        analyticsProvider.overrideWithValue(analytics),
        shareCardComposerProvider.overrideWithValue(fakeComposer),
      ],
    );
    addTearDown(c.dispose);
    await c.read(ritualProvider.notifier).initialize();

    await c.read(shareCardProvider.notifier).compose();

    expect(c.read(shareCardProvider).status, ShareStatus.failure);
    expect(analytics.events, isEmpty);
    expect(repo.calls.where((x) => x.startsWith('markShared')), isEmpty);
  });
}

/// 假合成器：绕过真实 Canvas，返回固定字节。
class _StubComposer extends ShareCardComposer {
  _StubComposer(this.bytes) : super();

  final Uint8List bytes;

  @override
  Future<Uint8List> compose({
    required Card card,
    required CardCopy copy,
    required Draw draw,
    required Uint8List? snapshot,
    required String dateLabel,
    String? objectName,
  }) async => bytes;
}
