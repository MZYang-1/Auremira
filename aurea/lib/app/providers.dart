import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/clock.dart';
import '../core/tokens/aurea_space.dart';
import '../data/content/content_repository.dart';
import '../domain/models/deck.dart';
import '../domain/models/enums.dart';
import '../domain/models/object_spec.dart';
import '../domain/models/profile.dart';
import '../domain/pure/reading_gate.dart';
import '../domain/ritual/ritual_controller.dart';
import '../domain/ritual/ritual_state.dart';
import '../domain/services/ritual_repository.dart';
import '../features/share/share_actions.dart';
import '../features/settings/settings_model.dart';
import '../features/share/share_card_composer.dart';
import '../features/share/share_provider.dart';
import 'purchase_service.dart';
import '../platform/analytics.dart';
import '../platform/device.dart';
import '../platform/haptics.dart';
import '../platform/notifications.dart';
import '../platform/store_kit.dart';
import '../stage/video/video_object_stage_controller.dart';
import '../stage/object_stage_controller.dart';
import '../stage/object_state.dart';

/// 全局 Provider 装配（前端详细设计 §3）。

/// 时间源。测试覆盖为 [FixedClock]。
final clockProvider = Provider<Clock>((ref) => const SystemClock());

/// 灵物舞台控制器（轨 2 视频实现）。
///
/// 业务代码只依赖 [ObjectStageController] 契约，无需改动。
/// 视频素材缺失/解码失败时控制器自动降级到 Canvas 假舞台视觉，
/// 见 [VideoObjectStageController.videoReady]。
final stageProvider = Provider<ObjectStageController>((ref) {
  final controller = VideoObjectStageController();
  ref.onDispose(controller.dispose);
  return controller;
});

/// 触觉能力。设置里关闭后降级为 [NoopHaptics]（§14 触觉可关）。
///
/// 测试可直接覆盖本 Provider；默认实现会跟随 [experienceSettingsProvider]。
final hapticsProvider = Provider<AureaHaptics>((ref) {
  final enabled =
      ref.watch(experienceSettingsProvider).value?.hapticsEnabled ?? true;
  return enabled ? ChannelHaptics() : const NoopHaptics();
});

/// 本地通知能力。Swift 侧未实现时 [ChannelNotifications] 自动降级。
final notificationsProvider = Provider<AureaNotifications>(
  (ref) => ChannelNotifications(),
);

/// 设备探测。测试覆盖为 [StaticDeviceProbe]。
final deviceProbeProvider = Provider<DeviceProbe>(
  (ref) => ChannelDeviceProbe(),
);

/// 当前画质档位（含"立即降档、延迟升档"的迟滞）。
///
/// 舞台与埋点都从这里读，不要各自去问原生通道。
final deviceTierProvider = NotifierProvider<DeviceTierNotifier, RenderTier>(
  DeviceTierNotifier.new,
);

class DeviceTierNotifier extends Notifier<RenderTier> {
  StreamSubscription<RenderTier>? _subscription;
  bool _disposed = false;

  @override
  RenderTier build() {
    final probe = ref.watch(deviceProbeProvider);
    final monitor = DeviceMonitor(probe);
    ref.onDispose(() {
      _disposed = true;
      unawaited(_subscription?.cancel());
      unawaited(monitor.dispose());
    });
    unawaited(_start(monitor));
    // 首帧先按 high 渲染，探测结果回来后立刻修正
    return RenderTier.high;
  }

  Future<void> _start(DeviceMonitor monitor) async {
    await monitor.start();
    if (_disposed) return;
    if (kDebugMode) {
      debugPrint('[device] 档位确定：raw=${monitor.raw} tier=${monitor.tier}');
    }
    state = monitor.tier;
    _subscription = monitor.onTierChanged.listen((tier) {
      if (!kDebugMode) {
        if (!_disposed) state = tier;
        return;
      }
      debugPrint('[device] 档位变化 → ${tier.name}');
      if (!_disposed) state = tier;
    });
  }
}

/// 蓄力时长。生产固定 3 秒（设计规范 §9.2 标注"不可改"）；
/// 测试覆盖为极短时长以避免 3 秒等待。
final ritualChargeDurationProvider = Provider<Duration>(
  (ref) => AureaMotion.ritual,
);

/// 阅读最短停留时长。生产固定 3 秒（设计规范 §9 S6）；
/// 测试覆盖为极短时长，避免单测真的等 3 秒。
final readingMinDwellProvider = Provider<Duration>(
  (ref) => ReadingGate.minDwell,
);

/// 牌组与文案。启动时加载一次并缓存。
final deckProvider = FutureProvider<Deck>((ref) async {
  return const ContentRepository().loadDeck();
});

/// 灵物元数据（收藏架用）。素材未入包时用程序化绘制兜底，不依赖图片。
final objectsProvider = FutureProvider<List<ObjectSpec>>((ref) async {
  return (await const ContentRepository().loadBundle()).objects;
});

/// 通知本地数据（一次加载，供 S4 展示/设置页复用）。
final notificationLinesProvider = FutureProvider<List<String>>((ref) async {
  return (await const ContentRepository().loadBundle()).notificationLines;
});

/// 用户档案（生日、seed、命名、当前灵物）。
/// AsyncNotifier 而非 Notifier：首次读取要访问数据库。
final profileProvider = AsyncNotifierProvider<ProfileNotifier, Profile>(
  ProfileNotifier.new,
);

class ProfileNotifier extends AsyncNotifier<Profile> {
  @override
  Future<Profile> build() async {
    final repo = ref.read(ritualRepositoryProvider);
    return await repo.profile() ??
        Profile(
          seed: await repo.profileSeed(),
          objectId: await repo.currentObjectId(),
        );
  }

  /// 写生日 → seed 变更。onboarding 之后仪式状态机需要重建（seed 变了）。
  Future<void> setBirthday(String birthday) async {
    await ref.read(ritualRepositoryProvider).setBirthday(birthday);
    ref.invalidateSelf();
  }

  Future<void> setObjectName(String name) async {
    await ref.read(ritualRepositoryProvider).setObjectName(name);
    ref.invalidateSelf();
  }

  Future<void> setObjectId(String objectId) async {
    await ref.read(ritualRepositoryProvider).setCurrentObjectId(objectId);
    ref.invalidateSelf();
  }

  /// 完成 onboarding（写 settings 标记）。
  Future<void> completeOnboarding() async {
    await ref
        .read(ritualRepositoryProvider)
        .setSettingValue('onboarding_completed', '1');
  }
}

/// StoreKit 2 能力。测试可覆盖为 [NoopStoreGateway] 或假实现。
///
/// 非 iOS（含 flutter test 的默认平台）直接用降级实现：
/// 既避免无谓的通道等待，也不会让测试被 8 秒超时计时器绊住。
final storeGatewayProvider = Provider<StoreGateway>((ref) {
  if (kIsWeb || defaultTargetPlatform != TargetPlatform.iOS) {
    return const NoopStoreGateway();
  }
  return ChannelStoreGateway();
});

/// 购买编排 + 外部交易监听（§16.4）。
///
/// 首次装配时注册 `Transaction.updates` 与 resumed 对账；启动时的一次性对账
/// 由 [EntitlementsNotifier.build] 完成，避免在 build 期 invalidate 其他 Provider。
final purchaseServiceProvider = Provider<StorePurchaseService>((ref) {
  final service = StorePurchaseService(
    gateway: ref.watch(storeGatewayProvider),
    repository: ref.watch(ritualRepositoryProvider),
    analytics: ref.watch(analyticsProvider),
    onEntitlementsChanged: () => ref.invalidate(entitlementsProvider),
  );

  final subscription = service.gateway.updates.listen(
    (update) => unawaited(service.handleUpdate(update)),
    onError: (Object _) {},
  );
  final lifecycle = AppLifecycleListener(
    onStateChange: (state) {
      if (state == AppLifecycleState.resumed) {
        unawaited(service.reconcile());
      }
    },
  );
  ref.onDispose(() {
    subscription.cancel();
    lifecycle.dispose();
  });

  return service;
});

/// 已解锁的 SKU 集合（免费灵物不在集合里，按 `ObjectSpec.isFree` 判断）。
final entitlementsProvider =
    AsyncNotifierProvider<EntitlementsNotifier, Set<String>>(
      EntitlementsNotifier.new,
    );

class EntitlementsNotifier extends AsyncNotifier<Set<String>> {
  @override
  Future<Set<String>> build() async {
    final repo = ref.read(ritualRepositoryProvider);
    final local = await repo.unlockedSkus();

    // StoreKit currentEntitlements 是权威；本地缺的补上，本地多的保留
    //（可能是网络问题导致的临时缺失，不误删用户已付费的内容）。
    final remote = await ref.read(storeGatewayProvider).currentEntitlements();
    var changed = false;
    for (final item in remote) {
      if (local.contains(item.sku)) continue;
      await repo.addEntitlement(
        sku: item.sku,
        transactionId: item.transactionId,
        purchasedAtMs: item.purchasedAtMs,
        source: 'sync',
      );
      changed = true;
    }
    return changed ? await repo.unlockedSkus() : local;
  }

  bool isUnlocked({required bool isFree, required String sku}) {
    if (isFree) return true;
    return state.value?.contains(sku) ?? false;
  }

  Future<void> record({
    required String sku,
    required String transactionId,
    required int purchasedAtMs,
    required String source,
  }) async {
    await ref
        .read(ritualRepositoryProvider)
        .addEntitlement(
          sku: sku,
          transactionId: transactionId,
          purchasedAtMs: purchasedAtMs,
          source: source,
        );
    ref.invalidateSelf();
  }
}

/// 通知授权/时间开关（settings 表的轻量镜像）。
final notificationSettingsProvider =
    AsyncNotifierProvider<NotificationSettingsNotifier, NotificationSettings>(
      NotificationSettingsNotifier.new,
    );

class NotificationSettings {
  const NotificationSettings({required this.enabled, required this.time});

  final bool enabled;
  final String time; // 'HH:mm'
}

class NotificationSettingsNotifier extends AsyncNotifier<NotificationSettings> {
  @override
  Future<NotificationSettings> build() async {
    final repo = ref.read(ritualRepositoryProvider);
    return NotificationSettings(
      enabled: await repo.settingValue('notification_enabled') == '1',
      time: await repo.settingValue('notification_time') ?? '08:00',
    );
  }

  Future<void> setEnabled(bool enabled) async {
    await ref
        .read(ritualRepositoryProvider)
        .setSettingValue('notification_enabled', enabled ? '1' : '0');
    ref.invalidateSelf();
  }

  Future<void> setTime(String time) async {
    await ref
        .read(ritualRepositoryProvider)
        .setSettingValue('notification_time', time);
    ref.invalidateSelf();
  }
}

/// 仪式仓储。**必须在 main 中覆盖为 sqlite3 实现**（或测试用内存实现）。
final ritualRepositoryProvider = Provider<RitualRepository>((ref) {
  throw UnimplementedError('ritualRepositoryProvider 必须在 main 中覆盖');
});

final ritualProvider = NotifierProvider<RitualController, RitualState>(
  RitualController.new,
);

/// 埋点。M2 接 TelemetryDeck，测试覆盖为 [RecordingAnalytics]。
final analyticsProvider = Provider<AureaAnalytics>((ref) {
  return const NoopAnalytics();
});

/// 分享卡片合成器。测试可覆盖为注入假解码器的实例。
final shareCardComposerProvider = Provider<ShareCardComposer>((ref) {
  return ShareCardComposer();
});

/// 相册保存 / 系统分享动作。测试覆盖为 [FakeShareActions]。
final shareActionsProvider = Provider<ShareActions>((ref) {
  return const DeviceShareActions();
});

/// 分享卡片合成状态。
final shareCardProvider = NotifierProvider<ShareCardNotifier, ShareCardState>(
  ShareCardNotifier.new,
);

/// 体验设置（触觉 / 声音 / Reduce Motion 覆盖）。§7.3
final experienceSettingsProvider =
    AsyncNotifierProvider<ExperienceSettingsNotifier, ExperienceSettings>(
      ExperienceSettingsNotifier.new,
    );

class ExperienceSettingsNotifier extends AsyncNotifier<ExperienceSettings> {
  @override
  Future<ExperienceSettings> build() async {
    final repo = ref.read(ritualRepositoryProvider);
    return ExperienceSettings(
      hapticsEnabled: await repo.settingValue('haptics_enabled') != '0',
      soundEnabled: await repo.settingValue('sound_enabled') != '0',
      reduceMotionMode: ReduceMotionMode.fromWire(
        await repo.settingValue('reduce_motion_override'),
      ),
    );
  }

  Future<void> setHapticsEnabled(bool value) => _write(
    'haptics_enabled',
    value,
    (s) => s.copyWith(hapticsEnabled: value),
  );

  Future<void> setSoundEnabled(bool value) =>
      _write('sound_enabled', value, (s) => s.copyWith(soundEnabled: value));

  Future<void> setReduceMotionMode(ReduceMotionMode value) => _write(
    'reduce_motion_override',
    value,
    (s) => s.copyWith(reduceMotionMode: value),
  );

  Future<void> _write(
    String key,
    Object value,
    ExperienceSettings Function(ExperienceSettings) next,
  ) async {
    // wire 值用枚举名，避免写字面量被 R21 当 UI 文案扫描
    final wire = value is bool
        ? (value ? '1' : '0')
        : (value as ReduceMotionMode).name;
    await ref.read(ritualRepositoryProvider).setSettingValue(key, wire);
    final current = state.value ?? const ExperienceSettings();
    state = AsyncValue.data(next(current));
  }
}

/// 法务文案（免责声明 / 隐私政策 / 条款），静态 JSON 资产。
final legalCopyProvider = FutureProvider<LegalCopy>((ref) async {
  final raw = await rootBundle.loadString('assets/content/legal_en.json');
  final json = jsonDecode(raw) as Map<String, dynamic>;
  return LegalCopy(
    disclaimer: json['disclaimer'] as String,
    privacyPolicy: json['privacyPolicy'] as String,
    terms: json['terms'] as String,
  );
});

/// 清空所有本地数据（设置页 Data 分组，二次确认后调用）。
final eraseAllProvider = Provider<Future<void> Function()>((ref) {
  return () async {
    // 仓储层负责清空 draws / entitlements / settings / profiles / copy_stats；
    // StoreKit 权益不在本地库，重装后可恢复（设置页文案需如实说明）。
    await ref.read(ritualRepositoryProvider).eraseAll();
    ref.invalidate(experienceSettingsProvider);
    ref.invalidate(notificationSettingsProvider);
    ref.invalidate(profileProvider);
    ref.invalidate(entitlementsProvider);
    ref.invalidate(ritualProvider);
  };
});
