import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'providers.dart';
import '../features/launch/launch_screen.dart';
import '../features/collection/collection_screen.dart';
import '../features/onboarding/onboarding_screen.dart';
import '../features/ritual/ritual_screen.dart';
import '../features/settings/settings_screen.dart';
import '../features/share/share_screen.dart';

/// 路由表。
///
/// P0 页面（前端详细设计 §9）：启动 → onboarding → 主场景 → 指引 → 分享 →
/// 收藏架 → 付费墙 → 设置 → 法务。W1–W2 只落地启动与主场景，
/// 其余在 W3–W4 补。
final routerProvider = Provider<GoRouter>((ref) {
  // 购买回调在此一次性装配；页面仍只依赖可注入签名，测试可单独覆盖。
  final purchase = ref.read(purchaseServiceProvider);
  return GoRouter(
    initialLocation: '/',
    routes: <RouteBase>[
      GoRoute(
        path: '/',
        name: 'launch',
        builder: (context, state) => const LaunchScreen(),
      ),
      GoRoute(
        path: '/onboarding',
        name: 'onboarding',
        builder: (context, state) => const OnboardingScreen(),
      ),
      GoRoute(
        path: '/ritual',
        name: 'ritual',
        builder: (context, state) => const RitualScreen(),
      ),
      GoRoute(
        path: '/collection',
        name: 'collection',
        builder: (context, state) =>
            CollectionScreen(purchaseHandler: purchase.handle),
      ),
      GoRoute(
        path: '/share',
        name: 'share',
        builder: (context, state) => const ShareScreen(),
      ),
      GoRoute(
        path: '/settings',
        name: 'settings',
        builder: (context, state) =>
            SettingsScreen(restoreHandler: purchase.restoreAll),
      ),
    ],
  );
});
