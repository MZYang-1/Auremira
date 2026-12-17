import Flutter
import StoreKit
import UIKit

/// StoreKit 2 通道（前端详细设计 §16.3）。
///
/// 无后端方案成立的关键：只接受 `VerificationResult.verified`，
/// unverified 交易一律不解锁。`finish()` 由 Dart 侧权益落库后显式调用，
/// 顺序不能反，否则掉电会丢单。
class StoreKitChannel: NSObject, FlutterStreamHandler {
  static let methodName = "aurea/storekit"
  static let eventName = "aurea/storekit_updates"

  /// **必须由 AppDelegate 强持有**：方法回调是 `[weak self]`，
  /// 实例释放后原生不回 result，Dart Future 会永久挂起。
  @discardableResult
  static func register(with registrar: FlutterPluginRegistrar) -> StoreKitChannel {
    let methods = FlutterMethodChannel(
      name: methodName,
      binaryMessenger: registrar.messenger()
    )
    let events = FlutterEventChannel(
      name: eventName,
      binaryMessenger: registrar.messenger()
    )
    let channel = StoreKitChannel(methodChannel: methods, eventChannel: events)
    events.setStreamHandler(channel)
    return channel
  }

  private let methodChannel: FlutterMethodChannel
  private let eventChannel: FlutterEventChannel
  private var eventSink: FlutterEventSink?
  private var updatesTask: Task<Void, Never>?

  /// purchase() 拿到的交易对象，供 Dart 落库后按 id finish。
  /// 进程重启后缓存丢失是允许的：权益已落库，重复 finish 无意义。
  private let lock = NSLock()
  private var transactions: [String: Transaction] = [:]

  init(methodChannel: FlutterMethodChannel, eventChannel: FlutterEventChannel) {
    self.methodChannel = methodChannel
    self.eventChannel = eventChannel
    super.init()
    methodChannel.setMethodCallHandler { [weak self] call, result in
      guard let self else {
        result(FlutterError(code: "UNAVAILABLE", message: "channel deallocated", details: nil))
        return
      }
      self.handle(call, result: result)
    }
    startUpdates()
  }

  deinit {
    updatesTask?.cancel()
  }

  // MARK: - FlutterStreamHandler

  func onListen(
    withArguments arguments: Any?,
    eventSink: @escaping FlutterEventSink
  ) -> FlutterError? {
    self.eventSink = eventSink
    return nil
  }

  func onCancel(withArguments arguments: Any?) -> FlutterError? {
    self.eventSink = nil
    return nil
  }

  // MARK: - 方法分发

  private func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "queryProducts":
      queryProducts(call.arguments, result: result)
    case "purchase":
      purchase(call.arguments, result: result)
    case "currentEntitlements":
      currentEntitlements(result: result)
    case "restore":
      restore(result: result)
    case "finishTransaction":
      finishTransaction(call.arguments, result: result)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func queryProducts(_ arguments: Any?, result: @escaping FlutterResult) {
    guard let ids = arguments as? [String], !ids.isEmpty else {
      failOnMain("INVALID_ARGS", message: "sku list missing", result: result)
      return
    }
    Task {
      do {
        let products = try await Product.products(for: ids)
        let wire = products.map { product in
          [
            "sku": product.id,
            "displayPrice": product.displayPrice,
            "displayName": product.displayName,
          ]
        }
        finishOnMain(wire, result: result)
      } catch {
        failOnMain("PRODUCT_ERROR", message: error.localizedDescription, result: result)
      }
    }
  }

  private func purchase(_ arguments: Any?, result: @escaping FlutterResult) {
    guard let sku = arguments as? String, !sku.isEmpty else {
      failOnMain("INVALID_ARGS", message: "sku missing", result: result)
      return
    }
    Task {
      do {
        let products = try await Product.products(for: [sku])
        guard let product = products.first else {
          failOnMain("PRODUCT_NOT_FOUND", message: sku, result: result)
          return
        }
        let outcome = try await product.purchase()
        switch outcome {
        case .success(let verification):
          switch verification {
          case .verified(let transaction):
            cache(transaction)
            // 不在这里 finish：Dart 先落库，再回调 finishTransaction。
            finishOnMain(wire(transaction, state: "purchased"), result: result)
          case .unverified:
            finishOnMain(wire(nil, state: "failed", code: "UNVERIFIED"), result: result)
          }
        case .userCancelled:
          finishOnMain(wire(nil, state: "cancelled"), result: result)
        case .pending:
          finishOnMain(wire(nil, state: "pending"), result: result)
        @unknown default:
          finishOnMain(wire(nil, state: "failed", code: "UNKNOWN_RESULT"), result: result)
        }
      } catch {
        failOnMain("PURCHASE_ERROR", message: error.localizedDescription, result: result)
      }
    }
  }

  private func currentEntitlements(result: @escaping FlutterResult) {
    Task {
      var items: [[String: Any]] = []
      for await verification in Transaction.currentEntitlements {
        switch verification {
        case .verified(let transaction):
          guard transaction.revocationDate == nil else { continue }
          cache(transaction)
          items.append(self.wire(transaction, state: "purchased"))
        case .unverified:
          continue
        }
      }
      finishOnMain(items, result: result)
    }
  }

  private func restore(result: @escaping FlutterResult) {
    Task {
      do {
        try await AppStore.sync()
        var items: [[String: Any]] = []
        for await verification in Transaction.currentEntitlements {
          guard case .verified(let transaction) = verification,
                transaction.revocationDate == nil else { continue }
          cache(transaction)
          items.append(self.wire(transaction, state: "restored"))
        }
        finishOnMain(items, result: result)
      } catch {
        failOnMain("RESTORE_ERROR", message: error.localizedDescription, result: result)
      }
    }
  }

  private func finishTransaction(_ arguments: Any?, result: @escaping FlutterResult) {
    guard let args = arguments as? [String: Any],
          let identifier = args["transactionId"] as? String else {
      failOnMain("INVALID_ARGS", message: "transactionId missing", result: result)
      return
    }
    guard let transaction = cached(identifier) else {
      // 重启后缓存丢失，权益已在本地，静默返回即可。
      finishOnMain(nil, result: result)
      return
    }
    Task {
      await transaction.finish()
      removeCached(identifier)
      finishOnMain(nil, result: result)
    }
  }

  // MARK: - 外部交易事件

  /// 回放未 finish 的交易 + 其他设备购买 + 退款/撤销 + Ask to Buy 批准。
  private func startUpdates() {
    updatesTask = Task.detached { [weak self] in
      for await verification in Transaction.updates {
        guard let self else { return }
        switch verification {
        case .verified(let transaction):
          self.cache(transaction)
          let state = transaction.revocationDate == nil ? "purchased" : "revoked"
          self.push(self.wire(transaction, state: state))
        case .unverified:
          self.push(self.wire(nil, state: "failed", code: "UNVERIFIED"))
        }
      }
    }
  }

  private func push(_ body: [String: Any]) {
    guard let sink = eventSink else { return }
    if Thread.isMainThread {
      sink(body)
    } else {
      DispatchQueue.main.async { sink(body) }
    }
  }

  // MARK: - wire 与线程

  private func wire(
    _ transaction: Transaction?,
    state: String,
    code: String? = nil,
    sku: String? = nil
  ) -> [String: Any] {
    var body: [String: Any] = [
      "state": state,
      "sku": sku ?? transaction?.productID ?? "",
    ]
    if let transaction = transaction {
      body["transactionId"] = String(transaction.id)
      body["purchasedAtMs"] = Int(transaction.purchaseDate.timeIntervalSince1970 * 1000)
    }
    if let code = code {
      body["code"] = code
    }
    return body
  }

  private func finishOnMain(_ value: Any?, result: @escaping FlutterResult) {
    if Thread.isMainThread {
      result(value)
    } else {
      DispatchQueue.main.async { result(value) }
    }
  }

  private func failOnMain(
    _ code: String,
    message: String,
    result: @escaping FlutterResult
  ) {
    finishOnMain(
      FlutterError(code: code, message: message, details: nil),
      result: result
    )
  }

  private func cache(_ transaction: Transaction) {
    lock.lock()
    defer { lock.unlock() }
    transactions[String(transaction.id)] = transaction
  }

  private func cached(_ identifier: String) -> Transaction? {
    lock.lock()
    defer { lock.unlock() }
    return transactions[identifier]
  }

  private func removeCached(_ identifier: String) {
    lock.lock()
    defer { lock.unlock() }
    transactions.removeValue(forKey: identifier)
  }
}
