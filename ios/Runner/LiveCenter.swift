import ActivityKit
import UIKit
import UserNotifications
import os

/// Brings the `LiveState` to the lock screen: as a Live Activity, as a
/// notification at the end of a rest, and as one when a workout seems left open.
@MainActor
enum LiveCenter {
  private static let log = Logger(subsystem: "zenith", category: "LiveCenter")
  static let restNotification = "rest"
  static let stillNotification = "still"

  /// A button of the Live Activity. The app may run without a window here, or be
  /// started for this only.
  static func tapped(_ button: String, set: String, at time: Date) async {
    if let next = LiveStore.state?.tap(button, set: set, at: time.milliseconds), LiveStore.change(next) {
      LiveBridge.shared.tapped()
    }
    await refresh()
  }

  private static var last: Task<Void, Never>?

  /// One after the other, so that an older state cannot arrive last.
  static func refresh() async {
    let before = last
    let task = Task {
      await before?.value
      let current = LiveStore.state?.now
      announce(current)
      remind(current?.reminder)
      if #available(iOS 16.2, *) { await show(current) }
    }
    last = task
    await task.value
  }

  /// The system delivers the notification, whether the app runs or not. One that
  /// was delivered stays until something is done.
  private static func announce(_ current: LiveState.Current?) {
    let center = UNUserNotificationCenter.current()
    let now = Date().milliseconds
    guard let current, let rest = current.rest else {
      center.removePendingNotificationRequests(withIdentifiers: [restNotification])
      center.removeDeliveredNotifications(withIdentifiers: [restNotification])
      return
    }
    guard current.mode(now) == .rest else { return }
    center.removeDeliveredNotifications(withIdentifiers: [restNotification])
    let content = UNMutableNotificationContent()
    content.title = current.card.restOver
    content.body = current.step.alert
    // iOS has no vibration without a sound, and none that can be switched off
    // for a sound: the settings of the phone decide that.
    if current.card.sound == true {
      content.sound = UNNotificationSound(named: UNNotificationSoundName(RestSound.file))
    } else {
      content.sound = current.card.vibrate ? .default : nil
    }
    let trigger = UNTimeIntervalNotificationTrigger(
      timeInterval: Double(rest.end - now) / 1000, repeats: false)
    // Without permission this fails, and there is nothing to do about it.
    center.add(UNNotificationRequest(identifier: restNotification, content: content, trigger: trigger))
  }

  /// Moves with every set. One that was delivered stays until the workout goes
  /// on or ends.
  private static func remind(_ reminder: LiveState.Reminder?) {
    let center = UNUserNotificationCenter.current()
    guard let reminder else {
      center.removePendingNotificationRequests(withIdentifiers: [stillNotification])
      center.removeDeliveredNotifications(withIdentifiers: [stillNotification])
      return
    }
    let left = reminder.at - Date().milliseconds
    guard left > 0 else { return }
    center.removeDeliveredNotifications(withIdentifiers: [stillNotification])
    let content = UNMutableNotificationContent()
    content.title = reminder.title
    content.body = reminder.text()
    content.sound = .default
    let trigger = UNTimeIntervalNotificationTrigger(timeInterval: Double(left) / 1000, repeats: false)
    // The same identifier replaces the one before. Without permission this
    // fails, and there is nothing to do about it.
    center.add(UNNotificationRequest(identifier: stillNotification, content: content, trigger: trigger))
  }

  @available(iOS 16.2, *)
  private static func show(_ current: LiveState.Current?) async {
    let attributes = current.map(WorkoutAttributes.init)
    var running: Activity<WorkoutAttributes>?
    for activity in Activity<WorkoutAttributes>.activities {
      let isAlive = activity.activityState == .active || activity.activityState == .stale
      if isAlive, running == nil, activity.attributes.isSame(as: attributes) {
        running = activity
      } else {
        await activity.end(nil, dismissalPolicy: .immediate)
      }
    }
    guard let current, let attributes else { return }
    let state = WorkoutAttributes.ContentState(current, at: Date().milliseconds)
    let content = ActivityContent(state: state, staleDate: state.restEnd)
    if let running {
      if running.content.state != state { await running.update(content) }
      return
    }
    guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
    do {
      // Only possible while the app is in front. The app shows the card again
      // whenever it comes there.
      _ = try Activity.request(attributes: attributes, content: content)
    } catch {
      log.info("No Live Activity: \(error)")
    }
  }
}

@available(iOS 16.2, *)
extension WorkoutAttributes {
  fileprivate init(_ current: LiveState.Current) {
    workout = current.card.workout
    startedAt = Date(milliseconds: current.card.startedAt)
    restUntil = current.card.restUntil
  }

  fileprivate func isSame(as other: WorkoutAttributes?) -> Bool {
    workout == other?.workout && startedAt == other?.startedAt
  }
}

@available(iOS 16.2, *)
extension WorkoutAttributes.ContentState {
  init(_ current: LiveState.Current, at now: Int) {
    let step = current.step
    let mode = current.mode(now)
    let isResting = mode == .rest
    self.mode = mode
    title = step.title
    set = step.set
    face = step.faces[mode]
    over = isResting ? step.faces[.over] : nil
    restStart = isResting ? current.rest.map { Date(milliseconds: $0.start) } : nil
    restEnd = isResting ? current.rest.map { Date(milliseconds: $0.end) } : nil
    elapsed = Double(current.clock?.elapsed ?? 0) / 1000
    runningSince = current.clock?.since.map(Date.init(milliseconds:))
    goalSeconds = Double(step.seconds)
    cover = current.card.cover
  }
}

extension Date {
  init(milliseconds: Int) { self.init(timeIntervalSince1970: Double(milliseconds) / 1000) }

  var milliseconds: Int { Int(timeIntervalSince1970 * 1000) }
}
