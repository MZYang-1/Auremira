import 'dart:async';

import 'package:aurea/app/providers.dart';
import 'package:aurea/app/purchase_service.dart';
import 'package:aurea/domain/models/object_spec.dart';
import 'package:aurea/platform/analytics.dart';
import 'package:aurea/platform/store_kit.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_ritual_repository.dart';

class FakeStoreGateway implements StoreGateway {
  StorePurchase purchaseResult = const StorePurchase(
    sku: 'aurea.object.tide',
    state: StorePurchaseState.purchased,
    transactionId: '1001',
    purchasedAtMs: 1700000000000,
  );
  List<StoreEntitlement> remote = const [
    StoreEntitlement(
      sku: 'aurea.object.orbit',
      transactionId: '2002',
      purchasedAtMs: 1700000001000,
    ),
  ];
  final finished = <String>[];

  @override
  Future<List<StoreProduct>> queryProducts(Set<String> ids) async => const [];

  @override
  Future<StorePurchase> purchase(String sku) async => purchaseResult;

  @override
  Future<List<StoreEntitlement>> currentEntitlements() async => remote;

  @override
  Future<List<StoreEntitlement>> restore() async => remote;

  @override
  Future<void> finishTransaction(String transactionId) async =>
      finished.add(transactionId);

  @override
  Stream<StorePurchase> get updates => const Stream<StorePurchase>.empty();
}

const tide = ObjectSpec(
  id: 'tide',
  name: 'Tide',
  sku: 'aurea.object.tide',
  isFree: false,
  priceLabel: '\$2.99',
  sortOrder: 2,
  description: 'Liquid.',
  previewAsset: '',
);

void main() {
  late FakeRitualRepository repo;
  late FakeStoreGateway gateway;
  late RecordingAnalytics analytics;
  late StorePurchaseService service;
  late int invalidations;

  setUp(() {
    repo = FakeRitualRepository();
    gateway = FakeStoreGateway();
    analytics = RecordingAnalytics();
    invalidations = 0;
    service = StorePurchaseService(
      gateway: gateway,
      repository: repo,
      analytics: analytics,
      onEntitlementsChanged: () => invalidations++,
    );
  });

  test('验签通过的购买先落库再 finish，并触发权益刷新', () async {
    expect(await service.purchase(tide), isTrue);

    expect(repo.calls, contains('addEntitlement(aurea.object.tide, purchase)'));
    expect(gateway.finished, ['1001']);
    expect(invalidations, 1);
    expect(
      analytics.events.map((e) => e.event),
      containsAll(['purchase_started', 'purchase_completed']),
    );
    expect(service.lastState, StorePurchaseState.purchased);
  });

  test('unverified 交易不解锁、不 finish，并记失败埋点', () async {
    gateway.purchaseResult = const StorePurchase(
      sku: 'aurea.object.tide',
      state: StorePurchaseState.failed,
      code: 'UNVERIFIED',
    );

    expect(await service.purchase(tide), isFalse);
    expect(repo.calls, isEmpty);
    expect(gateway.finished, isEmpty);
    expect(analytics.events.map((e) => e.event), contains('purchase_failed'));
    expect(
      analytics.events
          .firstWhere((e) => e.event == 'purchase_failed')
          .properties['code'],
      'UNVERIFIED',
    );
  });

  test('用户取消静默返回，不落库', () async {
    gateway.purchaseResult = const StorePurchase(
      sku: 'aurea.object.tide',
      state: StorePurchaseState.cancelled,
    );

    expect(await service.purchase(tide), isFalse);
    expect(service.lastState, StorePurchaseState.cancelled);
    expect(repo.calls, isEmpty);
    expect(gateway.finished, isEmpty);
  });

  test('Ask to Buy 待批准不落库，记录 pending 供付费墙说明', () async {
    gateway.purchaseResult = const StorePurchase(
      sku: 'aurea.object.tide',
      state: StorePurchaseState.pending,
    );

    expect(await service.purchase(tide), isFalse);
    expect(service.lastState, StorePurchaseState.pending);
    expect(repo.calls, isEmpty);
  });

  test('restore 落库全部权威权益，来源记为 restore', () async {
    expect(await service.restoreAll(), isTrue);
    expect(repo.calls, contains('addEntitlement(aurea.object.orbit, restore)'));
    expect(invalidations, 1);
  });

  test('空 restore 返回 false，不刷新权益', () async {
    gateway.remote = const [];
    expect(await service.restoreAll(), isFalse);
    expect(invalidations, 0);
  });

  test('对账只补缺不删多', () async {
    repo.unlocked.add('aurea.object.tide');

    await service.reconcile();

    expect(
      repo.unlocked,
      containsAll(['aurea.object.tide', 'aurea.object.orbit']),
    );
    expect(repo.calls, contains('addEntitlement(aurea.object.orbit, sync)'));
    expect(repo.calls.where((c) => c.startsWith('removeEntitlement')), isEmpty);
  });

  test('退款/撤销是显式事件，立即移除本地权益', () async {
    repo.unlocked.add('aurea.object.tide');

    await service.handleUpdate(
      const StorePurchase(
        sku: 'aurea.object.tide',
        state: StorePurchaseState.revoked,
        transactionId: '1001',
      ),
    );

    expect(repo.unlocked, isEmpty);
    expect(repo.calls, contains('removeEntitlement(aurea.object.tide)'));
    expect(invalidations, 1);
  });

  test('handle 回调签名可直接注入付费墙与设置页', () async {
    expect(await service.handle(tide, restore: false), isTrue);
    expect(await service.handle(tide, restore: true), isTrue);
    expect(repo.calls, contains('addEntitlement(aurea.object.orbit, restore)'));
  });

  test('启动时 entitlementsProvider 用 StoreKit 权威列表补齐本地', () async {
    final container = ProviderContainer(
      overrides: [
        ritualRepositoryProvider.overrideWithValue(repo),
        storeGatewayProvider.overrideWithValue(gateway),
        analyticsProvider.overrideWithValue(analytics),
      ],
    );
    addTearDown(container.dispose);

    final unlocked = await container.read(entitlementsProvider.future);

    expect(unlocked, contains('aurea.object.orbit'));
    expect(repo.calls, contains('addEntitlement(aurea.object.orbit, sync)'));
  });
}
