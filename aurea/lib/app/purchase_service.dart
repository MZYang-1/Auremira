import 'package:flutter/foundation.dart';

import '../domain/models/object_spec.dart';
import '../domain/services/ritual_repository.dart';
import '../platform/analytics.dart';
import '../platform/store_kit.dart';

/// 购买编排：把 StoreKit 契约接到 UI 回调与本地权益缓存（§16.4）。
///
/// 职责边界：
/// - 只接受验签通过的交易（[StorePurchase.isGranted]），unverified 一律拒绝
/// - 权益**先落库、再 finish**，掉电不丢单
/// - StoreKit `currentEntitlements` 是权威；本地缓存只补缺、不删多余
/// - 撤销/退款走显式删除，不走"本地多余不删"的容错分支
class StorePurchaseService {
  StorePurchaseService({
    required this.gateway,
    required this.repository,
    required this.analytics,
    required this.onEntitlementsChanged,
  });

  final StoreGateway gateway;
  final RitualRepository repository;
  final AureaAnalytics analytics;
  final VoidCallback onEntitlementsChanged;

  /// 最近一次购买结果，供付费墙区分"取消静默"/"待批准"/"失败"。
  StorePurchaseState? lastState;

  /// 直接匹配 PaywallSheet / SettingsScreen 的可注入回调签名。
  Future<bool> handle(ObjectSpec object, {required bool restore}) {
    return restore ? restoreAll() : purchase(object);
  }

  Future<bool> purchase(ObjectSpec object) async {
    final sku = object.sku;
    if (object.isFree || sku.isEmpty) return false;

    analytics.track('purchase_started', properties: {'sku': sku});
    try {
      final result = await gateway.purchase(sku);
      lastState = result.state;
      if (result.isGranted && result.transactionId != null) {
        await _grant(
          sku: sku,
          transactionId: result.transactionId!,
          purchasedAtMs: result.purchasedAtMs,
          source: result.state == StorePurchaseState.restored
              ? 'restore'
              : 'purchase',
        );
        analytics.track(
          'purchase_completed',
          properties: {'sku': sku, 'price': object.priceLabel},
        );
        return true;
      }
      if (result.state == StorePurchaseState.failed) {
        analytics.track(
          'purchase_failed',
          properties: {'sku': sku, 'code': result.code ?? ''},
        );
      }
      return false;
    } on StoreGatewayException catch (e) {
      analytics.track(
        'purchase_failed',
        properties: {'sku': sku, 'code': e.code},
      );
      return false;
    }
  }

  Future<bool> restoreAll() async {
    analytics.track('restore_started');
    try {
      final items = await gateway.restore();
      for (final item in items) {
        await repository.addEntitlement(
          sku: item.sku,
          transactionId: item.transactionId,
          purchasedAtMs: item.purchasedAtMs,
          source: 'restore',
        );
      }
      if (items.isNotEmpty) onEntitlementsChanged();
      return items.isNotEmpty;
    } on StoreGatewayException catch (e) {
      analytics.track('purchase_failed', properties: {'code': e.code});
      return false;
    }
  }

  /// 启动与 resumed 对账。本地缺的补上，本地多的保留（可能是网络问题）。
  Future<void> reconcile() async {
    try {
      final items = await gateway.currentEntitlements();
      if (items.isEmpty) return;
      for (final item in items) {
        await repository.addEntitlement(
          sku: item.sku,
          transactionId: item.transactionId,
          purchasedAtMs: item.purchasedAtMs,
          source: 'sync',
        );
      }
      onEntitlementsChanged();
    } on StoreGatewayException catch (_) {
      // 对账失败不阻断使用；下次 resumed 再试。
    }
  }

  /// 处理外部交易事件：其他设备购买、退款/撤销、待批准转为有效。
  Future<void> handleUpdate(StorePurchase update) async {
    if (update.sku.isEmpty) return;
    if (update.state == StorePurchaseState.revoked) {
      await repository.removeEntitlement(update.sku);
      onEntitlementsChanged();
      return;
    }
    if (update.isGranted && update.transactionId != null) {
      await _grant(
        sku: update.sku,
        transactionId: update.transactionId!,
        purchasedAtMs: update.purchasedAtMs,
        source: 'sync',
      );
    }
  }

  Future<void> _grant({
    required String sku,
    required String transactionId,
    required int purchasedAtMs,
    required String source,
  }) async {
    await repository.addEntitlement(
      sku: sku,
      transactionId: transactionId,
      purchasedAtMs: purchasedAtMs,
      source: source,
    );
    await gateway.finishTransaction(transactionId);
    onEntitlementsChanged();
  }
}
