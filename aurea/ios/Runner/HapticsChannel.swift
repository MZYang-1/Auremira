import CoreHaptics
import Flutter
import UIKit

/// Core Haptics 平台通道（前端详细设计 §11.1）。
///
/// Flutter 的 `HapticFeedback` 只有离散档位，做不出"随蓄力渐强"。
/// 这里用一段连续事件 + `CHHapticDynamicParameter` 实时改强度。
///
/// 通道名：`aurea/haptics`
/// 方法：`startRamp` / `updateIntensity` / `stop` / `impact` / `transient`
///
/// **不支持 Core Haptics 的设备**返回 `UNAVAILABLE` 错误，
/// Dart 侧 `ChannelHaptics` 收到后永久降级到 Flutter 离散档位。
final class HapticsChannel {
  static let channelName = "aurea/haptics"

  private let channel: FlutterMethodChannel
  private var engine: CHHapticEngine?
  private var rampPlayer: CHHapticAdvancedPatternPlayer?

  init(channel: FlutterMethodChannel) {
    self.channel = channel
    channel.setMethodCallHandler { [weak self] call, result in
      self?.handle(call, result: result)
    }
  }

  private var supportsHaptics: Bool {
    CHHapticEngine.capabilitiesForHardware().supportsHaptics
  }

  // MARK: - 分发

  private func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    guard supportsHaptics else {
      result(
        FlutterError(
          code: "UNAVAILABLE",
          message: "设备不支持 Core Haptics",
          details: nil
        )
      )
      return
    }

    let args = call.arguments as? [String: Any] ?? [:]

    do {
      switch call.method {
      case "startRamp":
        try startRamp()
        result(nil)
      case "updateIntensity":
        try updateIntensity(args["value"] as? Double ?? 0)
        result(nil)
      case "stop":
        stopRamp()
        result(nil)
      case "impact":
        try impact(args["kind"] as? String ?? "medium")
        result(nil)
      case "transient":
        try transient(
          intensity: args["intensity"] as? Double ?? 1.0,
          sharpness: args["sharpness"] as? Double ?? 0.5
        )
        result(nil)
      default:
        result(FlutterMethodNotImplemented)
      }
    } catch {
      // 引擎启动失败（后台/被打断）属**临时**错误：Dart 侧只对本次调用降级，
      // 不永久关闭原生通道。
      result(
        FlutterError(
          code: "HAPTICS_ERROR",
          message: error.localizedDescription,
          details: nil
        )
      )
    }
  }

  // MARK: - 引擎

  private func ensureEngine() throws -> CHHapticEngine {
    if let engine = engine {
      return engine
    }
    let created = try CHHapticEngine()
    created.isAutoShutdownEnabled = true

    // 系统中断（来电、切后台）：丢弃 player，下次调用时重建
    created.stoppedHandler = { [weak self] _ in
      DispatchQueue.main.async {
        self?.rampPlayer = nil
        self?.engine = nil
      }
    }
    // 引擎被系统重置后必须重新 start
    created.resetHandler = { [weak self] in
      DispatchQueue.main.async {
        self?.rampPlayer = nil
        try? self?.engine?.start()
      }
    }

    try created.start()
    engine = created
    return created
  }

  // MARK: - 蓄力渐强

  private func startRamp() throws {
    let engine = try ensureEngine()
    stopRamp()

    // 连续事件时长给足（30s），实际由 stop() 结束；开启 loop 防止提前静音
    let event = CHHapticEvent(
      eventType: .hapticContinuous,
      parameters: [
        CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.0),
        CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.2),
      ],
      relativeTime: 0,
      duration: 30
    )
    let pattern = try CHHapticPattern(events: [event], parameters: [])
    let player = try engine.makeAdvancedPlayer(with: pattern)
    player.loopEnabled = true
    try player.start(atTime: CHHapticTimeImmediate)
    rampPlayer = player
  }

  private func updateIntensity(_ value: Double) throws {
    guard let player = rampPlayer else { return }
    let v = Float(max(0.0, min(1.0, value)))
    // 强度跟随蓄力；锐度同步上移，让"越来越紧"能被感知到
    let params = [
      CHHapticDynamicParameter(
        parameterID: .hapticIntensityControl,
        value: v,
        relativeTime: 0
      ),
      CHHapticDynamicParameter(
        parameterID: .hapticSharpnessControl,
        value: 0.2 + 0.5 * v,
        relativeTime: 0
      ),
    ]
    try player.sendParameters(params, atTime: CHHapticTimeImmediate)
  }

  private func stopRamp() {
    if let player = rampPlayer {
      try? player.stop(atTime: CHHapticTimeImmediate)
    }
    rampPlayer = nil
  }

  // MARK: - 瞬态

  private func impact(_ kind: String) throws {
    switch kind {
    case "light":
      try transient(intensity: 0.4, sharpness: 0.4)
    case "medium":
      try transient(intensity: 0.7, sharpness: 0.5)
    case "heavy":
      try transient(intensity: 1.0, sharpness: 0.6)
    case "rigid":
      try transient(intensity: 0.9, sharpness: 1.0)
    default:
      try transient(intensity: 0.7, sharpness: 0.5)
    }
  }

  private func transient(intensity: Double, sharpness: Double) throws {
    let engine = try ensureEngine()
    let event = CHHapticEvent(
      eventType: .hapticTransient,
      parameters: [
        CHHapticEventParameter(
          parameterID: .hapticIntensity,
          value: Float(max(0.0, min(1.0, intensity)))
        ),
        CHHapticEventParameter(
          parameterID: .hapticSharpness,
          value: Float(max(0.0, min(1.0, sharpness)))
        ),
      ],
      relativeTime: 0
    )
    let pattern = try CHHapticPattern(events: [event], parameters: [])
    let player = try engine.makePlayer(with: pattern)
    try player.start(atTime: CHHapticTimeImmediate)
  }

  // MARK: - 注册

  /// **必须由调用方强持有返回的实例。**
  ///
  /// `setMethodCallHandler` 的闭包是 `[weak self]`，一旦实例被释放，
  /// 原生侧收到调用后什么都不做、**永远不回 result**，
  /// Dart 侧的 Future 会永久挂起（曾真实踩到：`_ = HapticsChannel(...)` 导致蓄力触觉全丢）。
  @discardableResult
  static func register(with registrar: FlutterPluginRegistrar) -> HapticsChannel {
    let channel = FlutterMethodChannel(
      name: channelName,
      binaryMessenger: registrar.messenger()
    )
    return HapticsChannel(channel: channel)
  }
}
