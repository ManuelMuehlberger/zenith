import AVFoundation
import UserNotifications
import os

/// The sound for the end of a rest: the notification carries it outside the
/// app, and this plays it while the app is in front.
@MainActor
enum RestSound {
  static let file = "rest_end.wav"

  private static let log = Logger(subsystem: "zenith", category: "RestSound")
  private static var player: AVAudioPlayer?

  /// Silent if the notification was delivered just now, before the app came to
  /// the front: that one has played it.
  static func play() {
    UNUserNotificationCenter.current().getDeliveredNotifications { delivered in
      let isSaid = delivered.contains { $0.request.identifier == "rest" }
      DispatchQueue.main.async { if !isSaid { start() } }
    }
  }

  private static func start() {
    guard let url = Bundle.main.url(forResource: file, withExtension: nil) else { return }
    do {
      // Ambient: music goes on, and the silent switch counts.
      let session = AVAudioSession.sharedInstance()
      try session.setCategory(.ambient, options: [.mixWithOthers])
      try session.setActive(true)
      player = try AVAudioPlayer(contentsOf: url)
      player?.play()
    } catch {
      log.info("No sound: \(error)")
    }
  }
}
