import 'package:aurea/app/providers.dart';
import 'package:aurea/data/content/content_parser.dart';
import 'package:aurea/domain/models/object_spec.dart';
import 'package:aurea/features/collection/collection_screen.dart';
import 'package:aurea/platform/haptics.dart';
import 'package:aurea/stage/fake/fake_object_stage_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_ritual_repository.dart';

Future<String> readObjects() async {
    final file = const String.fromEnvironment('AUREA_OBJECTS_JSON');
    // 测试里直接内联最小对象集，避免依赖文件系统路径
    if (file.isNotEmpty) return file;
    return '''
    {"version":1,"objects":[
      {"id":"ember","name":"Ember","sku":null,"unlockType":"free","priceTier":"Free","sortOrder":1,"description":"Warm light.","assets":{"preview":""}},
      {"id":"tide","name":"Tide","sku":"aurea.object.tide","unlockType":"paid","priceTier":"\$2.99","sortOrder":2,"description":"Liquid.","assets":{"preview":""}},
      {"id":"orbit","name":"Orbit","sku":"aurea.object.orbit","unlockType":"paid","priceTier":"\$2.99","sortOrder":3,"description":"Rings.","assets":{"preview":""}}
    ]}''';
}

void main() {
  late FakeRitualRepository repo;
  late FakeObjectStageController stage;
  late ProviderContainer container;

  setUp(() {
    repo = FakeRitualRepository();
    stage = FakeObjectStageController();
  });

  tearDown(() => container.dispose());

  /// 设为 iPhone 逻辑视口（默认 800x600 会让网格底部格子落在屏幕外）
  void usePhoneViewport(WidgetTester tester) {
    tester.view.physicalSize = const Size(390 * 3, 844 * 3);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
  }

  Future<void> pumpCollection(
    WidgetTester tester, {
    Future<bool> Function(ObjectSpec, {required bool restore})? handler,
    Set<String> unlocked = const {},
  }) async {
    repo.unlocked.addAll(unlocked);
    final raw = await readObjects();
    final objects = ContentParser.parseObjects(ContentParser.decode(raw));
    container = ProviderContainer(
      overrides: [
        ritualRepositoryProvider.overrideWithValue(repo),
        stageProvider.overrideWithValue(stage),
        hapticsProvider.overrideWithValue(NoopHaptics()),
        objectsProvider.overrideWithValue(AsyncValue.data(objects)),
      ],
    );
    usePhoneViewport(tester);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          home: CollectionScreen(purchaseHandler: handler),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }


  testWidgets('免费灵物标为 CURRENT，可切换已解锁灵物', (tester) async {
    await pumpCollection(tester, unlocked: {'aurea.object.tide'});

    expect(find.text('CURRENT'), findsOneWidget);
    expect(find.text('TIDE'), findsOneWidget);

    // tide 已解锁 → 点击后切为当前并返回
    await tester.tap(find.text('TIDE'));
    await tester.pumpAndSettle();

    expect(repo.objectId, 'tide');
    expect(stage.calls, contains('setObject(tide)'));
  });

  testWidgets('未解锁灵物点击打开付费墙，且未注入 handler 时购买按钮禁用', (
    tester,
  ) async {
    await pumpCollection(tester);

    await tester.tap(find.text('ORBIT'));
    await tester.pumpAndSettle();

    expect(find.text('Unlock · \$2.99'), findsOneWidget);
    expect(
      find.text('Purchases are not available in this build.'),
      findsOneWidget,
    );
    expect(find.text('Restore purchases'), findsOneWidget);
  });

  testWidgets('注入购买 handler 后付费墙可完成购买', (tester) async {
    var purchased = false;
    await pumpCollection(
      tester,
      handler: (object, {required restore}) async {
        purchased = true;
        return true;
      },
    );

    await tester.tap(find.text('ORBIT'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Unlock · \$2.99'));
    await tester.pumpAndSettle();

    expect(purchased, isTrue);
  });
}
