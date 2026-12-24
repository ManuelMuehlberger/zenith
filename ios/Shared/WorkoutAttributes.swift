import ActivityKit
import Foundation

/// The words of one state, as lib/domain/live_card.dart wrote them. Null where
/// a time stands instead.
struct LiveFace: Codable, Hashable {
  struct Button: Codable, Hashable {
    enum Look: String, Codable { case main, quiet, light }

    let action: String
    let label: String
    let look: Look

    private enum CodingKeys: String, CodingKey { case action = "do", label, look }
  }

  let line: String
  let goal: String?
  let right: String?
  let big: String?
  let buttons: [Button]
  let bar: Bool
  let lead: String
  let short: String?
  let dot: String?
}

/// The states of a step, named like LiveMode in lib/domain/live_card.dart.
enum LiveMode: String, Codable { case work, rest, over, run, pause }

/// What the app hands to the extension that draws the Live Activity. The whole
/// must stay below 4 KB, so it holds the current step only.
@available(iOS 16.2, *)
struct WorkoutAttributes: ActivityAttributes {
  struct ContentState: Codable, Hashable {
    let mode: LiveMode
    let title: String

    /// The set that is up, empty at the end of the workout.
    let set: String
    let face: LiveFace

    /// The words after the rest: nobody tells the extension when it ends.
    let over: LiveFace?
    let restStart: Date?
    let restEnd: Date?

    /// Seconds that the cardio clock has collected, and since when it runs.
    let elapsed: Double
    let runningSince: Date?

    /// The seconds that cardio goes for.
    let goalSeconds: Double
    let cover: String?
  }

  let workout: String
  let startedAt: Date
  let restUntil: String
}

/// The pictures that the app draws for the extension. They lie in the folder
/// that both can read, so there are none when the App Group is missing.
enum LiveCovers {
  static var folder: URL? {
    guard let group = Bundle.main.object(forInfoDictionaryKey: "AppGroup") as? String else { return nil }
    return FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group)?
      .appendingPathComponent("LiveCovers", isDirectory: true)
  }
}

/// The addresses by which the card opens the app.
enum LiveTarget: String {
  case workout, finish, addExercise

  var url: URL { URL(string: "zenith://\(rawValue)")! }
}
