import Foundation
import os

/// Keeps the `LiveState` in one file, which is replaced as a whole. A tap is in
/// the file before anything shows it.
@MainActor
enum LiveStore {
  private static let log = Logger(subsystem: "zenith", category: "LiveStore")
  private static var isRead = false
  private static var kept: LiveState?

  /// Nil without a workout.
  static var state: LiveState? {
    if !isRead {
      isRead = true
      kept = read()
    }
    return kept
  }

  /// The card of the app, or nil without a workout.
  static func show(_ card: String?) throws {
    guard let card else {
      kept = nil
      isRead = true
      remove(file)
      if let covers = LiveCovers.folder { remove(covers) }
      return
    }
    try set(state?.with(card) ?? LiveState(card))
  }

  /// False if it cannot be written: nothing has changed then.
  static func change(_ next: LiveState) -> Bool {
    do {
      try set(next)
      return true
    } catch {
      log.error("Failed to keep the card: \(error)")
      return false
    }
  }

  private static func set(_ next: LiveState) throws {
    var folder = file.deletingLastPathComponent()
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    // A restored phone has no workout running.
    var values = URLResourceValues()
    values.isExcludedFromBackup = true
    try folder.setResourceValues(values)
    // The buttons work on the locked phone as well.
    try JSONEncoder().encode(next).write(
      to: file, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
    kept = next
    isRead = true
  }

  private static func read() -> LiveState? {
    guard FileManager.default.fileExists(atPath: file.path) else { return nil }
    do {
      return try JSONDecoder().decode(LiveState.self, from: Data(contentsOf: file))
    } catch {
      log.error("Failed to read the card: \(error)")
      return nil
    }
  }

  /// Only the last cover is kept.
  static func keepCover(_ key: String, png: Data) throws {
    guard let folder = LiveCovers.folder else {
      return log.error("No App Group: the Live Activity stays without a cover")
    }
    remove(folder)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    // The extension draws while the phone is locked.
    try png.write(
      to: folder.appendingPathComponent(key),
      options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
  }

  private static func remove(_ url: URL) {
    try? FileManager.default.removeItem(at: url)
  }

  private static let file = FileManager.default
    .urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
    .appendingPathComponent("Live/live.json")
}
