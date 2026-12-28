import Flutter
import UIKit
import UserNotifications

/// The other end of lib/services/live_activity_service.dart.
@MainActor
final class LiveBridge {
  static let shared = LiveBridge()

  private var channel: FlutterMethodChannel?

  /// Where the card opened the app, until the app asks for it.
  private var target: LiveTarget?
  private var hasAsked = false

  func connect(_ messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "zenith/live", binaryMessenger: messenger)
    channel.setMethodCallHandler { [weak self] call, result in self?.handle(call, result) }
    self.channel = channel
    hasAsked = false
  }

  func opened(_ target: LiveTarget) {
    if hasAsked {
      channel?.invokeMethod("opened", arguments: target.rawValue)
    } else {
      self.target = target
    }
  }

  /// Tells the app that something waits in the taps. In the background it gets
  /// a few seconds to store it; otherwise it does so when it comes back.
  func tapped() {
    guard let channel else { return }
    let application = UIApplication.shared
    var task = UIBackgroundTaskIdentifier.invalid
    let end = {
      application.endBackgroundTask(task)
      task = .invalid
    }
    task = application.beginBackgroundTask(expirationHandler: end)
    channel.invokeMethod("tapped", arguments: nil)
    DispatchQueue.main.asyncAfter(deadline: .now() + 5, execute: end)
  }

  private func handle(_ call: FlutterMethodCall, _ result: @escaping FlutterResult) {
    do {
      switch call.method {
      case "show":
        try LiveStore.show(call.arguments as? String)
        Task { await LiveCenter.refresh() }
        result(nil)
      case "keepCover":
        guard let arguments = call.arguments as? [String: Any],
          let key = arguments["key"] as? String,
          let png = arguments["png"] as? FlutterStandardTypedData
        else { return result(FlutterMethodNotImplemented) }
        try LiveStore.keepCover(key, png: png.data)
        result(nil)
      case "taps":
        let encoder = JSONEncoder()
        result(
          try (LiveStore.state?.taps ?? []).map { String(decoding: try encoder.encode($0), as: UTF8.self) })
      case "askPermission":
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { granted, _ in
          DispatchQueue.main.async {
            result(granted)
            // The rest that made the app ask runs already.
            if granted { Task { await LiveCenter.refresh() } }
          }
        }
      case "playRestEnd":
        RestSound.play()
        result(nil)
      case "openedWith":
        hasAsked = true
        result(target?.rawValue)
        target = nil
      default:
        result(FlutterMethodNotImplemented)
      }
    } catch {
      result(FlutterError(code: "live", message: "\(error)", details: nil))
    }
  }
}
