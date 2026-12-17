import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate {
  /// 自写平台通道实例。**必须强持有**：方法回调闭包是 `[weak self]`，
  /// 实例一旦释放，原生侧收到调用后不会回 result，Dart 侧 Future 永久挂起。
  private var hapticsChannel: HapticsChannel?
  private var deviceChannel: DeviceChannel?
  private var notificationsChannel: NotificationsChannel?
  private var storeKitChannel: StoreKitChannel?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    GeneratedPluginRegistrant.register(with: self)

    // 自写平台通道（前端详细设计 §11.1 / §13.1）。
    // Dart 侧对"通道不存在 / 设备不支持 / 超时"都有降级，这里的注册失败不影响启动。
    if let registrar = registrar(forPlugin: "AureaHaptics") {
      hapticsChannel = HapticsChannel.register(with: registrar)
    }
    if let registrar = registrar(forPlugin: "AureaDevice") {
      deviceChannel = DeviceChannel.register(with: registrar)
    }
    if let registrar = registrar(forPlugin: "AureaNotifications") {
      notificationsChannel = NotificationsChannel.register(with: registrar)
    }
    if let registrar = registrar(forPlugin: "AureaStoreKit") {
      storeKitChannel = StoreKitChannel.register(with: registrar)
    }

    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }
}
