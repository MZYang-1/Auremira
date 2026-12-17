import 'package:aurea/app/providers.dart';
import 'package:aurea/core/clock.dart';
import 'package:aurea/core/text/line_breaker.dart';
import 'package:aurea/core/tokens/aurea_type.dart';
import 'package:aurea/core/widgets/aurea_button.dart';
import 'package:aurea/domain/models/card.dart';
import 'package:aurea/domain/models/card_copy.dart';
import 'package:aurea/domain/models/deck.dart';
import 'package:aurea/domain/models/draw.dart';
import 'package:aurea/domain/models/enums.dart';
import 'package:aurea/domain/ritual/ritual_state.dart';
import 'package:aurea/features/reading/reading_view.dart';
import 'package:aurea/platform/haptics.dart';
import 'package:aurea/stage/fake/fake_object_stage_controller.dart';
import 'package:flutter/material.dart' hide Card, Orientation;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_ritual_repository.dart';

/// 阅读页 widget 测试（前端详细设计 §9 S6）。
///
/// 覆盖：逐行浮现、点击加速、Keep 闸门、Reduce Motion 降级、
/// 超 6 行折叠行动建议、分享入口显隐、恢复场景直接可读。
void main() {
  const shortText =
      'Nothing is wrong. You are just early. Stop treating the quiet like a warning.';
  const longText =
      'You have been calling it peace for a long time now, and it is actually '
      'avoidance, and somewhere inside you have known this for a while, even '
      'while you kept telling everyone that you were fine.';

  Deck buildDeck({String text = shortText}) => Deck(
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
        text: text,
        actions: const [
          'Leave one thing unfinished today, on purpose.',
          'Say no to the next invitation, without explaining why.',
          'Sit with the discomfort for five minutes.',
        ],
        revision: 1,
        isActive: true,
        firstPublishedAt: '2026-12-08',
      ),
    ],
  );

  Draw buildDraw() => const Draw(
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

  late FakeRitualRepository repo;
  late FixedClock clock;
  late ProviderContainer container;

  setUp(() {
    repo = FakeRitualRepository();
    clock = FixedClock(DateTime(2026, 12, 8, 9));
  });

  /// 视口设为 iPhone 逻辑尺寸，否则底部按钮落在视口外点不到。
  void usePhoneViewport(WidgetTester tester) {
    tester.view.physicalSize = const Size(390 * 3, 844 * 3);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
  }

  ProviderContainer makeContainer({String text = shortText}) {
    final c = ProviderContainer(
      overrides: [
        stageProvider.overrideWithValue(FakeObjectStageController()),
        hapticsProvider.overrideWithValue(const NoopHaptics()),
        ritualRepositoryProvider.overrideWithValue(repo),
        clockProvider.overrideWithValue(clock),
        ritualChargeDurationProvider.overrideWithValue(
          const Duration(milliseconds: 60),
        ),
        readingMinDwellProvider.overrideWithValue(
          const Duration(milliseconds: 50),
        ),
        deckProvider.overrideWith((ref) async => buildDeck(text: text)),
      ],
    );
    addTearDown(c.dispose);
    return c;
  }

  /// 把状态机驱动到"牌已揭晓、尚未阅读"。
  ///
  /// 用 `runAsync` 走真实异步：状态机内部有 Timer，fake async 下不好推进。
  Future<void> driveToRevealed(WidgetTester tester) async {
    await tester.runAsync(() async {
      final controller = container.read(ritualProvider.notifier);
      await controller.initialize();
      await controller.pressStart();
      final deadline = DateTime.now().add(const Duration(seconds: 5));
      while (container.read(ritualProvider).phase != RitualPhase.revealed) {
        if (DateTime.now().isAfter(deadline)) {
          fail('等待 revealed 超时，当前阶段：${container.read(ritualProvider).phase}');
        }
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
    });
  }

  Future<void> pumpReading(
    WidgetTester tester, {
    bool disableAnimations = false,
    TextScaler scaler = TextScaler.noScaling,
    VoidCallback? onShare,
  }) async {
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(
              size: const Size(390, 844),
              textScaler: scaler,
              disableAnimations: disableAnimations,
            ),
            child: SizedBox(
              width: 390,
              height: 844,
              child: ReadingView(draw: buildDraw(), onShare: onShare),
            ),
          ),
        ),
      ),
    );
  }

  /// 期望的断行结果（与实现同一套 LineBreaker 参数）。
  List<String> expectedLines(String text, {TextScaler scaler = TextScaler.noScaling}) =>
      LineBreaker(
        style: AureaType.reading,
        maxWidth: 390 - 24 * 2,
        textScaler: scaler,
      ).breakLines(text);

  /// 取主文案各行的目标不透明度（按 key 定位，不与按钮的 AnimatedOpacity 混淆）。
  List<double> lineOpacities(WidgetTester tester, int lineCount) => [
    for (var i = 0; i < lineCount; i++)
      tester
          .widget<AnimatedOpacity>(find.byKey(ValueKey('reading-line-$i')))
          .opacity,
  ];

  /// 实际渲染出来的行文本（key 挂在每行的 AnimatedOpacity 上）。
  List<String> renderedLines(WidgetTester tester, int lineCount) => [
    for (var i = 0; i < lineCount; i++)
      tester
          .widget<Text>(
            find.descendant(
              of: find.byKey(ValueKey('reading-line-$i')),
              matching: find.byType(Text),
            ),
          )
          .data!,
  ];

  AureaButton keepButton(WidgetTester tester) => tester.widget<AureaButton>(
    find.widgetWithText(AureaButton, 'Keep it'),
  );

  testWidgets('进入阅读页自动开始阅读，主文案逐行浮现', (WidgetTester tester) async {
    usePhoneViewport(tester);
    container = makeContainer();
    await driveToRevealed(tester);
    expect(container.read(ritualProvider).phase, RitualPhase.revealed);

    await pumpReading(tester);
    await tester.pump(); // post-frame：自动 readingStarted
    expect(container.read(ritualProvider).phase, RitualPhase.reading);

    final lines = expectedLines(shortText);
    expect(lines.length, greaterThanOrEqualTo(3));
    // 实际渲染的断行必须与共享 LineBreaker 完全一致（分享卡片靠它保持一致）
    expect(renderedLines(tester, lines.length), lines);

    // 第一行开始浮现时，其余行仍未显示
    await tester.pump(const Duration(milliseconds: 800));
    final opacities = lineOpacities(tester, lines.length);
    expect(opacities.first, 1.0);
    expect(opacities.skip(1).any((o) => o == 0.0), isTrue);
    await tester.pump(const Duration(milliseconds: 200));
  });

  testWidgets('点击加速：立即显示全部行', (WidgetTester tester) async {
    usePhoneViewport(tester);
    container = makeContainer();
    await driveToRevealed(tester);
    await pumpReading(tester);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    final lines = expectedLines(shortText);
    expect(lineOpacities(tester, lines.length).any((o) => o == 0.0), isTrue);

    await tester.tapAt(const Offset(8, 8));
    await tester.pump();

    expect(lineOpacities(tester, lines.length), everyElement(1.0));
    // flush completeReading 的最短停留定时器，避免测试结束时仍有 pending timer
    await tester.pump(const Duration(milliseconds: 200));
  });

  testWidgets('全部显示并满足最短停留后 Keep it 才可用，点击后进入 kept', (WidgetTester tester) async {
    usePhoneViewport(tester);
    container = makeContainer();
    await driveToRevealed(tester);
    await pumpReading(tester);
    await tester.pump();

    // 阅读未完成：按钮存在但禁用
    expect(keepButton(tester).onPressed, isNull);

    // 逐行浮现走完
    final lines = expectedLines(shortText);
    await tester.pump(
      Duration(milliseconds: lines.length * 1100 + 200),
    );
    await tester.pump(const Duration(milliseconds: 100));

    expect(container.read(ritualProvider).readingCompleted, isTrue);
    expect(keepButton(tester).onPressed, isNotNull);

    // 固定时钟不会随 pump 前进：显式推进 8 秒，模拟真实阅读时长
    clock.advance(const Duration(seconds: 8));

    await tester.ensureVisible(find.text('Keep it'));
    await tester.pump();
    await tester.tap(find.text('Keep it'));
    await tester.pump();

    expect(container.read(ritualProvider).phase, RitualPhase.kept);
    expect(repo.calls, contains('markKept(2026-12-08)'));
    expect(
      repo.calls.any((c) => c.startsWith('addReadingDwell')),
      isTrue,
    );
  });

  testWidgets('Reduce Motion：整段 400ms 淡入，不逐行等待', (WidgetTester tester) async {
    usePhoneViewport(tester);
    container = makeContainer();
    await driveToRevealed(tester);
    await pumpReading(tester, disableAnimations: true);
    await tester.pump();

    final lines = expectedLines(shortText);
    // 只推进 400ms（远小于逐行模式的总时长），全部行都已显示
    await tester.pump(const Duration(milliseconds: 400));
    expect(lineOpacities(tester, lines.length), everyElement(1.0));
    await tester.pump(const Duration(milliseconds: 200));
  });

  testWidgets('主文案超过 6 行时行动建议折叠为 More，可展开', (WidgetTester tester) async {
    usePhoneViewport(tester);
    container = makeContainer(text: longText);
    await driveToRevealed(tester);
    await pumpReading(tester, scaler: const TextScaler.linear(1.4));
    await tester.pump();

    expect(expectedLines(longText, scaler: const TextScaler.linear(1.4)).length,
        greaterThan(6));
    expect(find.text('More'), findsOneWidget);
    expect(find.textContaining('Leave one thing unfinished'), findsNothing);

    await tester.ensureVisible(find.text('More'));
    await tester.pump();
    await tester.tap(find.text('More'));
    await tester.pump();

    expect(find.textContaining('Leave one thing unfinished'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 200));
  });

  testWidgets('分享入口：未传 onShare 时不显示，传入后显示', (WidgetTester tester) async {
    usePhoneViewport(tester);
    container = makeContainer();
    await driveToRevealed(tester);
    await pumpReading(tester);
    await tester.pump();

    expect(find.text('Share this card'), findsNothing);

    await pumpReading(tester, onShare: () {});
    await tester.pump();
    expect(find.text('Share this card'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 200));
  });

  testWidgets('恢复场景（今日已抽未收）：直接显示全部并可收下', (WidgetTester tester) async {
    usePhoneViewport(tester);
    container = makeContainer();
    // 预置今日抽牌记录，模拟重开 App
    repo.draws['2026-12-08'] = buildDraw();
    await tester.runAsync(() async {
      await container.read(ritualProvider.notifier).initialize();
    });

    await pumpReading(tester);
    await tester.pump();

    final lines = expectedLines(shortText);
    expect(lineOpacities(tester, lines.length), everyElement(1.0));
    expect(container.read(ritualProvider).readingCompleted, isTrue);
    expect(keepButton(tester).onPressed, isNotNull);
    await tester.pump(const Duration(milliseconds: 200));
  });
}
