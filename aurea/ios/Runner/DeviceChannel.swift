import Flutter
import UIKit

/// 设备分级平台通道（前端详细设计 §13.1）。
///
/// 方法通道 `aurea/device`：`getInfo` / `startMonitoring` / `stopMonitoring`
/// 事件通道 `aurea/device/events`：电量 / 热状态 / 低电量模式变化时推送
///
/// Dart 侧负责**降档与回档的迟滞逻辑**（serious 立即降档，回到 nominal 稳定 30s 才升回），
/// 这里只如实上报原始状态。
final class DeviceChannel: NSObject {
  static let methodChannelName = "aurea/device"
  static let eventChannelName = "aurea/device/events"

  private let methodChannel: FlutterMethodChannel
  private let eventChannel: FlutterEventChannel
  private var sink: FlutterEventSink?
  private var monitoring = false

  init(
    methodChannel: FlutterMethodChannel,
    eventChannel: FlutterEventChannel
  ) {
    self.methodChannel = methodChannel
    self.eventChannel = eventChannel
    super.init()
    // 电量监测必须先开，否则首次 getInfo 的 batteryLevel 恒为 -1
    UIDevice.current.isBatteryMonitoringEnabled = true
    methodChannel.setMethodCallHandler { [weak self] call, result in
      self?.handle(call, result: result)
    }
    eventChannel.setStreamHandler(self)
  }

  // MARK: - 分发

  private func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "getInfo":
      result(currentInfo())
    case "startMonitoring":
      startMonitoring()
      result(currentInfo())
    case "stopMonitoring":
      stopMonitoring()
      result(nil)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  // MARK: - 采集

  private func currentInfo() -> [String: Any] {
    let device = UIDevice.current
    return [
      "modelId": Self.machineIdentifier(),
      "baseTier": Self.baseTier(for: Self.machineIdentifier()),
      "lowPowerMode": ProcessInfo.processInfo.isLowPowerModeEnabled,
      "thermal": Self.thermalName(ProcessInfo.processInfo.thermalState),
      "batteryLevel": device.isBatteryMonitoringEnabled ? device.batteryLevel : -1.0,
      "batteryState": Self.batteryStateName(device.batteryState),
      "systemVersion": device.systemVersion,
    ]
  }

  private func startMonitoring() {
    guard !monitoring else { return }
    monitoring = true

    let center = NotificationCenter.default
    center.addObserver(
      self,
      selector: #selector(onDeviceChanged),
      name: UIDevice.batteryLevelDidChangeNotification,
      object: nil
    )
    center.addObserver(
      self,
      selector: #selector(onDeviceChanged),
      name: UIDevice.batteryStateDidChangeNotification,
      object: nil
    )
    center.addObserver(
      self,
      selector: #selector(onDeviceChanged),
      name: ProcessInfo.thermalStateDidChangeNotification,
      object: nil
    )
    center.addObserver(
      self,
      selector: #selector(onDeviceChanged),
      name: .NSProcessInfoPowerStateDidChange,
      object: nil
    )
  }

  private func stopMonitoring() {
    guard monitoring else { return }
    monitoring = false
    NotificationCenter.default.removeObserver(self)
  }

  @objc private func onDeviceChanged() {
    guard let sink = sink else { return }
    // 通知可能来自任意线程，事件必须回到平台线程
    DispatchQueue.main.async { [weak self] in
      guard let self = self, let sink = self.sink else { return }
      sink(self.currentInfo())
    }
  }

  // MARK: - 机型与档位

  /// 'iPhone13,2' / 'iPad13,1'
  ///
  /// 模拟器上 `utsname.machine` 只给 'arm64'/'x86_64'，拿不到机型；
  /// 此时改读 Xcode 注入的 `SIMULATOR_MODEL_IDENTIFIER`，否则模拟器里无法验证档位映射。
  static func machineIdentifier() -> String {
    if let simulated = ProcessInfo.processInfo.environment["SIMULATOR_MODEL_IDENTIFIER"],
      !simulated.isEmpty
    {
      return simulated
    }
    var systemInfo = utsname()
    uname(&systemInfo)
    let mirror = Mirror(reflecting: systemInfo.machine)
    let identifier = mirror.children.reduce("") { partial, element in
      guard let value = element.value as? Int8, value != 0 else { return partial }
      return partial + String(UnicodeScalar(UInt8(bitPattern: value)))
    }
    return identifier.isEmpty ? "unknown" : identifier
  }

  /// 机型 → 基础档位（不含低电量/热状态降档）。
  ///
  /// - iPhone12,x = iPhone 11；iPhone13,x = iPhone 12；iPhone10,6 = iPhone X
  /// - iPhone 12 及以上（major ≥ 13）→ high
  /// - iPhone X–11（major 10–12）→ medium
  /// - 更低 → low
  /// - 非 iPhone（iPad / 模拟器）→ high
  static func baseTier(for identifier: String) -> String {
    guard identifier.hasPrefix("iPhone") else { return "high" }
    let body = identifier.dropFirst("iPhone".count)
    guard let major = Int(body.prefix { $0.isNumber }) else { return "low" }
    if major >= 13 { return "high" }
    if major >= 10 { return "medium" }
    return "low"
  }

  static func thermalName(_ state: ProcessInfo.ThermalState) -> String {
    switch state {
    case .nominal: return "nominal"
    case .fair: return "fair"
    case .serious: return "serious"
    case .critical: return "critical"
    @unknown default: return "nominal"
    }
  }

  static func batteryStateName(_ state: UIDevice.BatteryState) -> String {
    switch state {
    case .unknown: return "unknown"
    case .unplugged: return "unplugged"
    case .charging: return "charging"
    case .full: return "full"
    @unknown default: return "unknown"
    }
  }

  // MARK: - 注册

  /// **必须由调用方强持有返回的实例**（同 `HapticsChannel.register` 的理由：
  /// 方法回调是 `[weak self]`，实例释放后调用永远不返回）。
  @discardableResult
  static func register(with registrar: FlutterPluginRegistrar) -> DeviceChannel {
    let method = FlutterMethodChannel(
      name: methodChannelName,
      binaryMessenger: registrar.messenger()
    )
    let events = FlutterEventChannel(
      name: eventChannelName,
      binaryMessenger: registrar.messenger()
    )
    return DeviceChannel(methodChannel: method, eventChannel: events)
  }
}

// MARK: - FlutterStreamHandler

extension DeviceChannel: FlutterStreamHandler {
  func onListen(
    withArguments arguments: Any?,
    eventSink events: @escaping FlutterEventSink
  ) -> FlutterError? {
    sink = events
    startMonitoring()
    return nil
  }

  func onCancel(withArguments arguments: Any?) -> FlutterError? {
    sink = nil
    stopMonitoring()
    return nil
  }
}
