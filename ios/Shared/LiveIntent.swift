import AppIntents
import Foundation

/// A button of the Live Activity. The extension only names it; the system runs
/// it in the process of the app, which it starts without a window if needed.
@available(iOS 17.0, *)
struct LiveIntent: LiveActivityIntent {
  static let title: LocalizedStringResource = "Zenith"
  static let isDiscoverable = false

  @Parameter(title: "Button") var button: String
  @Parameter(title: "Set") var set: String

  init() {}

  init(button: String, set: String) {
    self.button = button
    self.set = set
  }

  func perform() async throws -> some IntentResult {
    #if !LIVE_CARD_EXTENSION
      await LiveCenter.tapped(button, set: set, at: Date())
    #endif
    return .result()
  }
}
