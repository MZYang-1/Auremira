import 'package:aurea/app/providers.dart';
import 'package:aurea/domain/models/enums.dart';
import 'package:aurea/features/settings/settings_model.dart';
import 'package:aurea/features/settings/settings_screen.dart';
import 'package:aurea/platform/haptics.dart';
import 'package:aurea/platform/notifications.dart';
import 'package:aurea/stage/fake/fake_object_stage_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_ritual_repository.dart';

/// 设置页与体验设置持久化（前端详细设计 §9 S10 / §7.3）。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeRitualRepository repo;
  late ProviderContainer container;

  void usePhoneViewport(WidgetTester tester) {
    tester.view.physicalSize = const Size(390 * 3, 844 * 3);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
  }

  setUp(() {
    repo = FakeRitualRepository();
    container = ProviderContainer(
      overrides: [
        ritualRepositoryProvider.overrideWithValue(repo),
        stageProvider.overrideWithValue(FakeObjectStageController()),
        hapticsProvider.overrideWithValue(const NoopHaptics()),
        notificationsProvider.overrideWithValue(const NoopNotifications()),
        legalCopyProvider.overrideWithValue(
          AsyncValue.data(
            const LegalCopy(
              disclaimer: 'Reflection only.',
              privacyPolicy: 'Data stays on device.',
              terms: 'No claims.',
            ),
          ),
        ),
      ],
    );
    addTearDown(container.dispose);
  });

  /// 滚到 ListView 深处的文字（懒加载下需先滚动才会构建）。
  Future<void> scrollTo(WidgetTester tester, String text) async {
    await tester.scrollUntilVisible(
      find.text(text),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
  }

  bool erasedNavigated = false;

  Future<void> pumpScreen(WidgetTester tester, {Future<bool> Function()? restore}) async {
    erasedNavigated = false;
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          home: SettingsScreen(
            restoreHandler: restore,
            onErased: () => erasedNavigated = true,
            version: '9.9.9',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  test('体验设置写入 settings 并更新状态', () async {
    final notifier = container.read(experienceSettingsProvider.notifier);

    await notifier.setHapticsEnabled(false);
    expect(repo.settings['haptics_enabled'], '0');
    expect(container.read(experienceSettingsProvider).value!.hapticsEnabled, isFalse);

    await notifier.setReduceMotionMode(ReduceMotionMode.off);
    expect(repo.settings['reduce_motion_override'], 'off');
    expect(
      container.read(experienceSettingsProvider).value!.reduceMotionMode,
      ReduceMotionMode.off,
    );
  });

  testWidgets('设置页展示全部分组，触觉可关、法务文案可见', (tester) async {
    // 用高视口让 ListView 一次性构建所有分组（懒加载下低视口找不到后续分组）
    tester.view.physicalSize = const Size(390 * 3, 1600 * 3);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    await pumpScreen(tester);

    expect(find.text('DAILY REMINDER'), findsOneWidget);
    expect(find.text('EXPERIENCE'), findsOneWidget);
    expect(find.text('COLLECTION'), findsOneWidget);
    expect(find.text('ABOUT'), findsOneWidget);
    expect(find.text('DATA'), findsOneWidget);
    expect(find.text('Version'), findsOneWidget);
    expect(find.text('9.9.9'), findsOneWidget);
    // 免责声明来自 JSON 资产（测试注入），避免 R21 扫描 dart 字面量
    expect(find.text('Reflection only.'), findsOneWidget);
    // 无账户登录项
    expect(find.textContaining('Sign in'), findsNothing);
  });

  testWidgets('未注入 restoreHandler 时 Restore purchases 禁用', (tester) async {
    usePhoneViewport(tester);
    await pumpScreen(tester);
    final row = tester.widget<InkWell>(
      find.ancestor(
        of: find.text('Restore purchases'),
        matching: find.byType(InkWell),
      ),
    );
    expect(row.onTap, isNull);
  });

  testWidgets('注入 restoreHandler 后点击成功，刷新权益并提示', (tester) async {
    usePhoneViewport(tester);
    var called = false;
    await pumpScreen(tester, restore: () async {
      called = true;
      return true;
    });

    await tester.ensureVisible(find.text('Restore purchases'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Restore purchases'));
    await tester.pumpAndSettle();
    expect(called, isTrue);
    expect(find.text('Purchases restored.'), findsOneWidget);
  });

  testWidgets('Erase everything 二次确认后清空仓储', (tester) async {
    usePhoneViewport(tester);
    await pumpScreen(tester);
    await scrollTo(tester, 'Erase everything');
    await tester.tap(find.text('Erase everything'));
    await tester.pumpAndSettle();
    // 取消不清空
    expect(find.text('Erase everything?'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(repo.calls.contains('eraseAll'), isFalse);

    await scrollTo(tester, 'Erase everything');
    await tester.tap(find.text('Erase everything'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Erase'));
    await tester.pumpAndSettle();
    expect(repo.calls.contains('eraseAll'), isTrue);
    expect(erasedNavigated, isTrue);
  });
}
