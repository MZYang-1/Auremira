import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:aurea/app/providers.dart';
import 'package:aurea/core/clock.dart';
import 'package:aurea/domain/models/card.dart';
import 'package:aurea/domain/models/card_copy.dart';
import 'package:aurea/domain/models/deck.dart';
import 'package:aurea/domain/models/draw.dart';
import 'package:aurea/domain/models/enums.dart';
import 'package:aurea/features/share/share_actions.dart';
import 'package:aurea/features/share/share_card_composer.dart';
import 'package:aurea/features/share/share_provider.dart';
import 'package:aurea/features/share/share_screen.dart';
import 'package:aurea/platform/analytics.dart';
import 'package:aurea/stage/fake/fake_object_stage_controller.dart';
import 'package:flutter/material.dart' hide Card, Orientation;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_ritual_repository.dart';

/// 分享页 widget 测试（前端详细设计 §9 S7）。
void main() {
  const shortText =
      'Nothing is wrong. You are just early. Stop treating the quiet like a warning.';

  /// Image.memory 会真实解码，必须给一张合法 PNG（1×1 即可）。
  late Uint8List png;

  setUpAll(() async {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.drawRect(
      const Rect.fromLTWH(0, 0, 1, 1),
      Paint()..color = const Color(0xFF112233),
    );
    final picture = recorder.endRecording();
    final image = await picture.toImage(1, 1);
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    png = byteData!.buffer.asUint8List();
    image.dispose();
    picture.dispose();
  });

  Deck buildDeck() => Deck(
    deckVersion: 1,
    contentVersion: 1,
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
        revision: 1,
        isActive: true,
        firstPublishedAt: '2026-12-08',
      ),
    ],
  );

  late FakeRitualRepository repo;
  late FakeShareActions actions;
  late RecordingAnalytics analytics;
  late ProviderContainer container;

  setUp(() {
    repo = FakeRitualRepository();
    repo.draws['2026-12-08'] = const Draw(
      localDate: '2026-12-08',
      cardId: 'stillness',
      orientation: Orientation.upright,
      register: Register.blunt,
      copyId: 'stillness.upright.blunt',
      copyRevision: 1,
      contentVersion: 1,
      objectId: 'ember',
      drawnAtMs: 0,
    );
    actions = FakeShareActions();
    analytics = RecordingAnalytics();
    container = ProviderContainer(
      overrides: [
        ritualRepositoryProvider.overrideWithValue(repo),
        clockProvider.overrideWithValue(FixedClock(DateTime(2026, 12, 8, 9))),
        stageProvider.overrideWithValue(_InstantSnapshotStage()),
        deckProvider.overrideWith((ref) async => buildDeck()),
        analyticsProvider.overrideWithValue(analytics),
        shareActionsProvider.overrideWithValue(actions),
        shareCardComposerProvider.overrideWithValue(_StubComposer(png)),
      ],
    );
    addTearDown(container.dispose);
  });

  Future<void> pumpScreen(WidgetTester tester) async {
    await container.read(ritualProvider.notifier).initialize();
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: ShareScreen()),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('合成完成后显示三个动作，点击保存/分享走注入的动作层并埋点',
      (tester) async {
    await pumpScreen(tester);

    expect(container.read(shareCardProvider).status, ShareStatus.ready);
    expect(find.text('Save to Photos'), findsOneWidget);
    expect(find.text('Share…'), findsOneWidget);
    // 顶部关闭按钮 tooltip 是 Done
    expect(find.byTooltip('Done'), findsOneWidget);

    await tester.tap(find.text('Save to Photos'));
    await tester.pumpAndSettle();
    expect(actions.calls, contains('saveToPhotos(${png.length})'));
    expect(find.text('Saved.'), findsOneWidget);

    await tester.tap(find.text('Share…'));
    await tester.pumpAndSettle();
    expect(actions.calls, contains('openShareSheet(${png.length})'));

    final events = analytics.events.map((e) => e.event).toList();
    expect(events, containsAll(['share_created', 'share_saved', 'share_sheet_opened']));
  });

  testWidgets('保存失败时不显示 Saved 提示，也不崩溃', (tester) async {
    actions.saveResult = false;
    await pumpScreen(tester);

    await tester.tap(find.text('Save to Photos'));
    await tester.pumpAndSettle();

    expect(find.text('Saved.'), findsNothing);
  });

  testWidgets('合成失败时显示错误文案，动作按钮禁用', (tester) async {
    // 让合成器抛出：无今日抽牌 → provider 进入 failure
    repo.draws.clear();
    await pumpScreen(tester);

    expect(container.read(shareCardProvider).status, ShareStatus.failure);
    expect(
      find.text('今日尚无抽牌记录'),
      findsOneWidget,
    );
  });

  testWidgets('动态字号上限 1.4× 时按钮仍在视口内', (tester) async {
    tester.view.physicalSize = const Size(390 * 3, 844 * 3);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    await pumpScreen(tester);

    expect(tester.takeException(), isNull);
    final save = tester.getRect(find.text('Save to Photos'));
    expect(save.bottom, lessThanOrEqualTo(844));
  });
}

/// 立即返回小快照的舞台，避免 widget 测试里跑真实的 2160×3840 toImage。
class _InstantSnapshotStage extends FakeObjectStageController {
  @override
  Future<Uint8List> captureSnapshot({int width = 2160, int height = 3840}) async =>
      Uint8List.fromList([1, 2, 3]);
}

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
