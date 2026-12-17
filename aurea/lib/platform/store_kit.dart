import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// StoreKit 2 购买交易状态。
///
/// wire 值由 Swift 侧写入，Dart 侧用枚举名比对，不在代码里散落字符串字面量
/// （R21 会把字面量当 UI 文案扫描）。
enum StorePurchaseState {
  purchased,
  restored,
  cancelled,
  pending,
  failed,
  deferred,
  revoked,
}

/// StoreKit 返回的真实商品信息。价格以这里为准，不用 objects.json 的占位文案。
class StoreProduct {
  const StoreProduct({
    required this.sku,
    required this.displayPrice,
    required this.displayName,
  });

  final String sku;
  final String displayPrice;
  final String displayName;
}

/// 经本地验签的有效权益（StoreKit `currentEntitlements` 的权威结果）。
class StoreEntitlement {
  const StoreEntitlement({
    required this.sku,
    required this.transactionId,
    required this.purchasedAtMs,
  });

  final String sku;
  final String transactionId;
  final int purchasedAtMs;
}

/// 一次购买/外部交易事件的结果。
class StorePurchase {
  const StorePurchase({
    required this.sku,
    required this.state,
    this.transactionId,
    this.purchasedAtMs = 0,
    this.code,
  });

  final String sku;
  final StorePurchaseState state;
  final String? transactionId;
  final int purchasedAtMs;
  final String? code;

  /// 只有验签通过的交易才能解锁。
  bool get isGranted =>
      state == StorePurchaseState.purchased ||
      state == StorePurchaseState.restored;
}

class StoreGatewayException implements Exception {
  const StoreGatewayException(this.code, this.message);

  final String code;
  final String message;

  @override
  String toString() => 'StoreGatewayException($code): $message';
}

/// 内购能力抽象（前端详细设计 §16.2）。
///
/// 无后端方案成立的前提：验证在设备端完成，只接受 StoreKit 2 的
/// `VerificationResult.verified`，绝不把 unverified 交易当权益。
abstract class StoreGateway {
  Future<List<StoreProduct>> queryProducts(Set<String> ids);

  Future<StorePurchase> purchase(String sku);

  /// 启动时对账的权威来源。只返回验签通过且未撤销的交易。
  Future<List<StoreEntitlement>> currentEntitlements();

  /// AppStore.sync() + 权威权益列表。
  Future<List<StoreEntitlement>> restore();

  /// 权益落库成功后才调用；否则掉电会丢单。
  Future<void> finishTransaction(String transactionId);

  /// 外部交易事件：其他设备购买、退款/撤销、Ask to Buy 批准。
  Stream<StorePurchase> get updates;
}

/// 测试 / 非 iOS / 原生通道缺失时的降级实现。
class NoopStoreGateway implements StoreGateway {
  const NoopStoreGateway();

  @override
  Future<List<StoreProduct>> queryProducts(Set<String> ids) async =>
      const <StoreProduct>[];

  @override
  Future<StorePurchase> purchase(String sku) async => StorePurchase(
    sku: sku,
    state: StorePurchaseState.failed,
    code: 'UNAVAILABLE',
  );

  @override
  Future<List<StoreEntitlement>> currentEntitlements() async =>
      const <StoreEntitlement>[];

  @override
  Future<List<StoreEntitlement>> restore() async => const <StoreEntitlement>[];

  @override
  Future<void> finishTransaction(String transactionId) async {}

  @override
  Stream<StorePurchase> get updates => const Stream<StorePurchase>.empty();
}

/// 与 Swift `StoreKitChannel.swift` 对应。
///
/// 超时分两档：
/// - 查询/对账/finish 用短超时，原生不回结果不能卡住启动；
/// - 购买/恢复必须等用户完成系统支付面板或 Apple ID 登录，
///   短超时会在用户输密码期间误判失败（同通知通道的教训，但时长相反）。
class ChannelStoreGateway implements StoreGateway {
  ChannelStoreGateway({
    MethodChannel? channel,
    EventChannel? events,
    this.shortTimeout = const Duration(seconds: 8),
    this.userActionTimeout = const Duration(minutes: 5),
  }) : _channel = channel ?? const MethodChannel('aurea/storekit'),
       _events = events ?? const EventChannel('aurea/storekit_updates') {
    if (kDebugMode) debugPrint('[storekit] 通道就绪，购买已启用');
  }

  final MethodChannel _channel;
  final EventChannel _events;
  final Duration shortTimeout;
  final Duration userActionTimeout;

  bool _nativeAvailable = true;
  Stream<StorePurchase>? _updates;

  Future<T?> _call<T>(
    String method,
    Object? arguments, {
    required Duration timeout,
  }) async {
    if (!_nativeAvailable) return null;
    try {
      return await _channel.invokeMethod<T>(method, arguments).timeout(timeout);
    } on MissingPluginException {
      _nativeAvailable = false;
      if (kDebugMode) debugPrint('[storekit] 通道未注册，购买不可用');
      return null;
    } on TimeoutException {
      if (kDebugMode) debugPrint('[storekit] $method 超时');
      return null;
    } on PlatformException catch (e) {
      if (kDebugMode) debugPrint('[storekit] $method 失败：${e.code}');
      return null;
    }
  }

  @override
  Future<List<StoreProduct>> queryProducts(Set<String> ids) async {
    final raw = await _call<List>(
      'queryProducts',
      ids.toList(),
      timeout: shortTimeout,
    );
    if (raw == null) return const <StoreProduct>[];
    return raw.whereType<Map>().map((m) {
      return StoreProduct(
        sku: m['sku'] as String? ?? '',
        displayPrice: m['displayPrice'] as String? ?? '',
        displayName: m['displayName'] as String? ?? '',
      );
    }).toList();
  }

  @override
  Future<StorePurchase> purchase(String sku) async {
    final raw = await _call<Map>('purchase', sku, timeout: userActionTimeout);
    if (raw == null) {
      return StorePurchase(
        sku: sku,
        state: StorePurchaseState.failed,
        code: 'UNAVAILABLE',
      );
    }
    return _parsePurchase(raw);
  }

  @override
  Future<List<StoreEntitlement>> currentEntitlements() async {
    final raw = await _call<List>(
      'currentEntitlements',
      null,
      timeout: shortTimeout,
    );
    return _parseEntitlements(raw);
  }

  @override
  Future<List<StoreEntitlement>> restore() async {
    final raw = await _call<List>('restore', null, timeout: userActionTimeout);
    return _parseEntitlements(raw);
  }

  @override
  Future<void> finishTransaction(String transactionId) async {
    await _call<void>('finishTransaction', {
      'transactionId': transactionId,
    }, timeout: shortTimeout);
  }

  @override
  Stream<StorePurchase> get updates {
    return _updates ??= _events
        .receiveBroadcastStream()
        .map((event) => _parsePurchase(event))
        .handleError((_) {});
  }

  List<StoreEntitlement> _parseEntitlements(List? raw) {
    if (raw == null) return const <StoreEntitlement>[];
    return raw
        .whereType<Map>()
        .map((m) {
          return StoreEntitlement(
            sku: m['sku'] as String? ?? '',
            transactionId: m['transactionId'] as String? ?? '',
            purchasedAtMs: (m['purchasedAtMs'] as num?)?.toInt() ?? 0,
          );
        })
        .where((e) => e.sku.isNotEmpty && e.transactionId.isNotEmpty)
        .toList();
  }

  StorePurchase _parsePurchase(Object? raw) {
    if (raw is! Map) {
      return StorePurchase(
        sku: '',
        state: StorePurchaseState.failed,
        code: 'INVALID_EVENT',
      );
    }
    return StorePurchase(
      sku: raw['sku'] as String? ?? '',
      state:
          _stateFromWire(raw['state'] as String?) ?? StorePurchaseState.failed,
      transactionId: raw['transactionId'] as String?,
      purchasedAtMs: (raw['purchasedAtMs'] as num?)?.toInt() ?? 0,
      code: raw['code'] as String?,
    );
  }

  StorePurchaseState? _stateFromWire(String? raw) {
    if (raw == null) return null;
    for (final state in StorePurchaseState.values) {
      if (raw == state.name) return state;
    }
    return null;
  }
}
