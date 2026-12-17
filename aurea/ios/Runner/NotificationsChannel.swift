import Flutter
import UIKit
import UserNotifications

/// 本地通知通道（前端详细设计 §9 S4、§14）。
///
/// P0 只做：授权 + 每日本地提醒。无服务端推送、无 payload。
/// **生日、灵物名字永不出现在通知内容里**——通知文案来自 assets/content/notifications_en.json，
/// 由 Dart 侧选择后通过 `scheduleDaily` 的 `lines` 参数传入。
class NotificationsChannel: NSObject {
  static let channelName = "aurea/notifications"

  /// **必须由 AppDelegate 强持有**（同 HapticsChannel：[weak self] 回调在实例释放后永不回 result）。
  @discardableResult
  static func register(with registrar: FlutterPluginRegistrar) -> NotificationsChannel {
    let channel = FlutterMethodChannel(
      name: channelName,
      binaryMessenger: registrar.messenger()
    )
    return NotificationsChannel(channel: channel)
  }

  private let channel: FlutterMethodChannel

  init(channel: FlutterMethodChannel) {
    self.channel = channel
    super.init()
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self else {
        // 实例被释放时必须回 result，否则 Dart Future 永久挂起
        result(FlutterError(code: "UNAVAILABLE", message: "channel deallocated", details: nil))
        return
      }
      self.handle(call, result: result)
    }
  }

  private func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "getPermission":
      getPermission(result: result)
    case "requestPermission":
      requestPermission(result: result)
    case "scheduleDaily":
      scheduleDaily(call.arguments, result: result)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func getPermission(result: @escaping FlutterResult) {
    UNUserNotificationCenter.current().getNotificationSettings { settings in
      DispatchQueue.main.async {
        result(self.wire(settings.authorizationStatus))
      }
    }
  }

  private func requestPermission(result: @escaping FlutterResult) {
    let center = UNUserNotificationCenter.current()
    center.requestAuthorization(options: [.alert, .sound]) { granted, error in
      DispatchQueue.main.async {
        if let error {
          result(FlutterError(code: "NOTIFICATION_ERROR", message: error.localizedDescription, details: nil))
          return
        }
        // 与 getPermission 一致：读回真实状态，不假设 granted 就等于 .authorized
        center.getNotificationSettings { settings in
          DispatchQueue.main.async {
            result(self.wire(settings.authorizationStatus))
          }
        }
      }
    }
  }

  private func scheduleDaily(_ arguments: Any?, result: @escaping FlutterResult) {
    guard let args = arguments as? [String: Any],
          let time = args["time"] as? String,
          let lines = args["lines"] as? [String], !lines.isEmpty else {
      result(FlutterError(code: "INVALID_ARGS", message: "time/lines missing", details: nil))
      return
    }
    let parts = time.split(separator: ":").compactMap { Int($0) }
    guard parts.count == 2, let hour = parts.first, let minute = parts.last,
          hour >= 0, hour < 24, minute >= 0, minute < 60 else {
      result(FlutterError(code: "INVALID_TIME", message: time, details: nil))
      return
    }

    let center = UNUserNotificationCenter.current()
    center.getNotificationSettings { settings in
      guard settings.authorizationStatus == .authorized else {
        DispatchQueue.main.async { result(nil) }
        return
      }
      center.removeAllPendingNotificationRequests()
      let content = UNMutableNotificationContent()
      content.sound = .default
      // 文案由 Dart 传入的列表确定性选取（本轮取第一条，后续按日期轮换）
      content.body = lines[0]
      var date = DateComponents()
      date.hour = hour
      date.minute = minute
      let trigger = UNCalendarNotificationTrigger(dateMatching: date, repeats: true)
      let request = UNNotificationRequest(
        identifier: "aurea.daily",
        content: content,
        trigger: trigger
      )
      center.add(request) { error in
        DispatchQueue.main.async {
          if let error {
            result(FlutterError(code: "NOTIFICATION_ERROR", message: error.localizedDescription, details: nil))
          } else {
            result(nil)
          }
        }
      }
    }
  }

  /// wire 值 = 枚举名，不用字面量（与 Dart 侧一致，避免 R21 误报与改名漏改）
  private func wire(_ status: UNAuthorizationStatus) -> String {
    switch status {
    case .authorized, .provisional, .ephemeral: return NotificationPermission.granted.rawValue
    case .denied: return NotificationPermission.denied.rawValue
    default: return NotificationPermission.undetermined.rawValue
    }
  }

  private enum NotificationPermission: String {
    case granted
    case denied
    case undetermined
  }
}
