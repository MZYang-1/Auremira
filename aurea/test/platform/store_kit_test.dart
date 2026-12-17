import 'package:aurea/platform/store_kit.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('aurea/storekit');
  final calls = <String>[];

  setUp(() {
    calls.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          calls.add(call.method);
          switch (call.method) {
            case 'queryProducts':
              return [
                {
                  'sku': 'aurea.object.tide',
                  'displayPrice': '\$3.00',
                  'displayName': 'Tide',
                },
              ];
            case 'purchase':
              return {
                'state': 'purchased',
                'sku': 'aurea.object.tide',
                'transactionId': '1001',
                'purchasedAtMs': 1700000000000,
              };
            case 'currentEntitlements':
            case 'restore':
              return [
                {
                  'sku': 'aurea.object.orbit',
                  'transactionId': '2002',
                  'purchasedAtMs': 1700000001000,
                },
              ];
            case 'finishTransaction':
              return null;
            default:
              return null;
          }
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  ChannelStoreGateway gateway() => ChannelStoreGateway(
    channel: channel,
    shortTimeout: const Duration(milliseconds: 200),
    userActionTimeout: const Duration(milliseconds: 200),
  );

  test('queryProducts 使用 StoreKit 返回的真实价格', () async {
    final products = await gateway().queryProducts({'aurea.object.tide'});
    expect(products, hasLength(1));
    expect(products.first.displayPrice, '\$3.00');
    expect(products.first.sku, 'aurea.object.tide');
  });

  test('purchase 解析验签通过的交易与 transactionId', () async {
    final result = await gateway().purchase('aurea.object.tide');
    expect(result.state, StorePurchaseState.purchased);
    expect(result.isGranted, isTrue);
    expect(result.transactionId, '1001');
    expect(result.purchasedAtMs, 1700000000000);
  });

  test('currentEntitlements / restore 返回权威权益列表', () async {
    final g = gateway();
    final current = await g.currentEntitlements();
    final restored = await g.restore();
    expect(current.single.sku, 'aurea.object.orbit');
    expect(restored.single.transactionId, '2002');
  });

  test('finishTransaction 带 transactionId 回传原生', () async {
    await gateway().finishTransaction('1001');
    expect(calls, contains('finishTransaction'));
  });

  test('未知 state 归为 failed，不误判为已购买', () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          if (call.method == 'purchase') {
            return {'state': 'something_new', 'sku': 'aurea.object.tide'};
          }
          return null;
        });

    final result = await gateway().purchase('aurea.object.tide');
    expect(result.state, StorePurchaseState.failed);
    expect(result.isGranted, isFalse);
  });

  test('通道缺失时立即降级，不等待超时', () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);

    final result = await gateway().purchase('aurea.object.tide');
    expect(result.state, StorePurchaseState.failed);
    expect(result.code, 'UNAVAILABLE');
    expect(await gateway().currentEntitlements(), isEmpty);
  });

  test('NoopStoreGateway 不返回任何权益', () async {
    const g = NoopStoreGateway();
    expect(await g.currentEntitlements(), isEmpty);
    expect((await g.purchase('aurea.object.tide')).isGranted, isFalse);
  });
}
