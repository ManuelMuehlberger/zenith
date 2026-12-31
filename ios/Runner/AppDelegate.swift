import Flutter
import UIKit
import UserNotifications

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    UNUserNotificationCenter.current().delegate = self
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    LiveBridge.shared.connect(engineBridge.applicationRegistrar.messenger())
    HealthBridge.shared.connect(engineBridge.applicationRegistrar.messenger())
    SecretBridge.shared.connect(engineBridge.applicationRegistrar.messenger())
    FolderBridge.shared.connect(engineBridge.applicationRegistrar.messenger())
    SignInBridge.shared.connect(engineBridge.applicationRegistrar.messenger())
  }

  /// In front, the app itself shows that the rest is over, vibrates and plays
  /// the sound. A workout that seems left open is said there too.
  override func userNotificationCenter(
    _ center: UNUserNotificationCenter,
    willPresent notification: UNNotification,
    withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
  ) {
    let isStill = notification.request.identifier == LiveCenter.stillNotification
    completionHandler(isStill ? [.banner, .list, .sound] : [])
  }

  override func userNotificationCenter(
    _ center: UNUserNotificationCenter,
    didReceive response: UNNotificationResponse,
    withCompletionHandler completionHandler: @escaping () -> Void
  ) {
    LiveBridge.shared.opened(.workout)
    completionHandler()
  }
}
