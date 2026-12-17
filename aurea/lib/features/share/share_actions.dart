import 'dart:typed_data';

import 'package:gal/gal.dart';
import 'package:share_plus/share_plus.dart';

/// 分享动作抽象（前端详细设计 §12.4）。
///
/// 生产实现 [DeviceShareActions]：保存相册走 `gal`（只需
/// `NSPhotoLibraryAddUsageDescription`，不申请完整相册权限，审核更友好）；
/// 系统分享走 `share_plus` + XFile。
///
/// UI 只依赖本契约，测试注入 [FakeShareActions]，不触发真实系统面板。
abstract class ShareActions {
  /// 保存 PNG 到相册。返回是否成功。
  Future<bool> saveToPhotos(Uint8List png);

  /// 打开系统分享面板。返回是否成功调起。
  Future<bool> openShareSheet(Uint8List png, {required String text});
}

class FakeShareActions implements ShareActions {
  FakeShareActions({this.saveResult = true, this.shareResult = true});

  bool saveResult;
  bool shareResult;
  final List<String> calls = <String>[];

  @override
  Future<bool> saveToPhotos(Uint8List png) async {
    calls.add('saveToPhotos(${png.length})');
    return saveResult;
  }

  @override
  Future<bool> openShareSheet(Uint8List png, {required String text}) async {
    calls.add('openShareSheet(${png.length})');
    return shareResult;
  }
}

/// 系统分享面板文本里的 App Store 链接。
///
/// 上线前替换 `id0000000000` 为真实 App ID（M2 TestFlight/提审清单）。
const String kAppStoreUrl = 'https://apps.apple.com/app/id0000000000';

/// 分享面板附带的文本：只有一句自我定位 + 链接，**不做任何承诺/占卜暗示**。
const String kShareCaption = 'A quiet moment, from Aurelight.\n$kAppStoreUrl';

class DeviceShareActions implements ShareActions {
  const DeviceShareActions();

  @override
  Future<bool> saveToPhotos(Uint8List png) async {
    try {
      await Gal.putImageBytes(png, name: 'aurea');
      return true;
    } catch (_) {
      // 用户拒绝"添加到相册"权限时也走这里：不崩溃，由 UI 提示结果
      return false;
    }
  }

  @override
  Future<bool> openShareSheet(Uint8List png, {required String text}) async {
    try {
      final file = XFile.fromData(
        png,
        mimeType: 'image/png',
        name: 'aurea.png',
      );
      await SharePlus.instance.share(ShareParams(files: [file], text: text));
      return true;
    } catch (_) {
      return false;
    }
  }
}
