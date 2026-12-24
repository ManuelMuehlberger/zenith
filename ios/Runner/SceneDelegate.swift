import Flutter
import UIKit

/// Finds out where a tap on the Live Activity wants to go.
class SceneDelegate: FlutterSceneDelegate {
  override func scene(
    _ scene: UIScene, willConnectTo session: UISceneSession, options: UIScene.ConnectionOptions
  ) {
    super.scene(scene, willConnectTo: session, options: options)
    open(options.urlContexts)
  }

  override func scene(_ scene: UIScene, openURLContexts contexts: Set<UIOpenURLContext>) {
    super.scene(scene, openURLContexts: contexts)
    open(contexts)
  }

  private func open(_ contexts: Set<UIOpenURLContext>) {
    guard let target = contexts.first?.url.host.flatMap(LiveTarget.init) else { return }
    LiveBridge.shared.opened(target)
  }
}
