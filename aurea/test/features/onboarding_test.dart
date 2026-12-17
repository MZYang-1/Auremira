import 'package:aurea/app/providers.dart';
import 'package:aurea/core/clock.dart';
import 'package:aurea/features/onboarding/onboarding_screen.dart';
import 'package:aurea/platform/notifications.dart';
import 'package:aurea/stage/fake/fake_object_stage_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_ritual_repository.dart';

void main() {
  testWidgets('首步显示视觉钩子文案，可推进到生日步', (tester) async {
    final repo = FakeRitualRepository();
    final stage = FakeObjectStageController();
    final container = ProviderContainer(
      overrides: [
        ritualRepositoryProvider.overrideWithValue(repo),
        stageProvider.overrideWithValue(stage),
        clockProvider.overrideWithValue(
          FixedClock(DateTime(2026, 12, 10, 9)),
        ),
        notificationsProvider.overrideWithValue(const NoopNotifications()),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: OnboardingScreen()),
      ),
    );

    expect(find.text('Something is waiting for you.'), findsOneWidget);
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(find.text('When were you born?'), findsOneWidget);
    expect(
      find.text('Stays on this device. Never uploaded.'),
      findsOneWidget,
    );
  });

  testWidgets('跳过生日后直接用设备种子，不会写入生日', (tester) async {
    final repo = FakeRitualRepository();
    final stage = FakeObjectStageController();
    final container = ProviderContainer(
      overrides: [
        ritualRepositoryProvider.overrideWithValue(repo),
        stageProvider.overrideWithValue(stage),
        clockProvider.overrideWithValue(
          FixedClock(DateTime(2026, 12, 10, 9)),
        ),
        notificationsProvider.overrideWithValue(const NoopNotifications()),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: OnboardingScreen()),
      ),
    );

    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Skip'));
    await tester.pumpAndSettle();

    expect(repo.birthday, isNull);
    expect(repo.calls.where((c) => c.startsWith('setBirthday')), isEmpty);
    expect(find.text('This is yours.'), findsOneWidget);
  });
}
