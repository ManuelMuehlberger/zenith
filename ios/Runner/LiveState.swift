import Foundation

/// The card that the app wrote, see lib/domain/live_card.dart. All times are
/// milliseconds.
struct LiveCard: Decodable {
  static let version = 1

  struct Step: Decodable {
    enum Kind: String, Decodable { case set, cardio, done, empty }

    /// The app writes a face for every mode that a step can have. One that is
    /// missing all the same must not end the app.
    struct Faces: Decodable {
      let work: LiveFace
      let rest, over, run, pause: LiveFace?

      subscript(mode: LiveMode) -> LiveFace {
        switch mode {
        case .work: work
        case .rest: rest ?? work
        case .over: over ?? work
        case .run: run ?? work
        case .pause: pause ?? work
        }
      }
    }

    let kind: Kind
    let title: String
    let exercise: String
    let set: String
    let reps: Int
    let kg: Double
    let seconds: Int
    let level: Int
    let rest: Int
    let clock: [Int?]?
    let alert: String
    let faces: Faces
  }

  /// The notification for a workout in which nothing happens, see
  /// lib/domain/still_on.dart.
  struct Remind: Decodable {
    let title: String
    /// With "{time}" where the time of the last set goes.
    let logged: String
    let none: String
    let last: Int?
    let kept: Int?
    let quiet: Int
    let cardio: Int
  }

  let v: Int
  /// Nil on a card of the version before.
  let remind: Remind?
  let workout: String
  let startedAt: Int
  let rest: [Int]?
  let restOver: String
  let restUntil: String
  let steps: [Step]
  let applied: Int
  let vibrate: Bool
  /// Missing on a card of the version before.
  let sound: Bool?
  let cover: String?

  /// Nil if another version of the app wrote it.
  static func read(_ json: String) -> LiveCard? {
    guard let card = try? JSONDecoder().decode(LiveCard.self, from: Data(json.utf8)),
      card.v == version, card.isWhole
    else { return nil }
    return card
  }

  /// Sets to log, and a last step that stays when all of them are gone.
  private var isWhole: Bool {
    steps.last?.set == "" && steps.dropLast().allSatisfy { !$0.set.isEmpty }
      && (rest.map { $0.count == 2 } ?? true)
      && steps.allSatisfy { $0.clock.map { $0.count == 2 && $0[0] != nil } ?? true }
  }
}

/// One tap with everything it changed, see LiveTap in lib/domain/live_card.dart.
struct LiveTap: Codable, Equatable {
  let n: Int
  let workout: String
  let action: String
  let exercise: String
  let set: String
  let reps: Int
  let kg: Double
  let seconds: Int
  let level: Int
  let at: Int
  let rest: [Int]?
  let clock: [Int?]?

  private enum CodingKeys: String, CodingKey {
    case n, workout, action = "do", exercise, set, reps, kg, seconds, level, at, rest, clock
  }
}

/// What the phone keeps of the running workout: the card that the app wrote, and
/// the taps that the app has not stored yet. Everything is decided by the app;
/// this only leads from one step to the next one. LiveState.kt and
/// test/helpers/fake_phone.dart follow the same rules, and
/// test/fixtures/live_taps.json holds all three to them.
struct LiveState: Codable {
  struct Rest: Equatable {
    let start: Int
    let end: Int
  }

  /// `since` is nil while the clock is paused.
  struct Clock: Equatable {
    let elapsed: Int
    let since: Int?

    init(elapsed: Int, since: Int?) {
      self.elapsed = elapsed
      self.since = since
    }

    init?(_ values: [Int?]?) {
      guard let values, values.count == 2, let elapsed = values[0] else { return nil }
      self.init(elapsed: elapsed, since: values[1])
    }

    /// The clock of the device can move back.
    func paused(at now: Int) -> Clock {
      Clock(elapsed: elapsed + (since.map { max(0, now - $0) } ?? 0), since: nil)
    }

    func at(_ now: Int) -> Int { elapsed + (since.map { now - $0 } ?? 0) }
  }

  /// For so long after a tap no other one counts, except after "+30 s": a double
  /// tap must not reach the button that took the place.
  private static let quiet = 500
  private static let extensionTime = 30_000

  /// Kept as it came, so that an update of the app in the middle of a workout
  /// cannot make the taps unreadable.
  private let json: String
  let taps: [LiveTap]
  private let quietUntil: Int

  init(_ json: String) { self.init(json: json, taps: [], quietUntil: 0) }

  private init(json: String, taps: [LiveTap], quietUntil: Int) {
    self.json = json
    self.taps = taps
    self.quietUntil = quietUntil
  }

  /// The card of the app, with the taps on top that it does not know yet.
  func with(_ json: String) -> LiveState {
    guard let next = LiveCard.read(json) else { return self }
    return LiveState(
      json: json,
      taps: taps.filter { $0.workout == next.workout && $0.n > next.applied },
      quietUntil: quietUntil)
  }

  /// When to ask whether the workout still goes on, and in what words.
  struct Reminder {
    let at: Int
    let last: Int?
    let title: String
    private let logged: String
    private let none: String

    fileprivate init(_ words: LiveCard.Remind, since: Int, last: Int?) {
      at = since + words.quiet
      self.last = last
      title = words.title
      logged = words.logged
      none = words.none
    }

    func text(in zone: TimeZone = .current) -> String {
      guard let last else { return none }
      let format = DateFormatter()
      format.locale = Locale(identifier: "en_US_POSIX")
      format.timeZone = zone
      format.dateFormat = "HH:mm"
      let time = format.string(from: Date(timeIntervalSince1970: Double(last) / 1000))
      return logged.replacingOccurrences(of: "{time}", with: time)
    }
  }

  /// What can be shown. Nil right after an update of the app, until it writes a
  /// new card.
  var now: Current? { LiveCard.read(json).map { Current($0, taps) } }

  /// The step that is up, with the rest and the clock that count for it.
  struct Current {
    let card: LiveCard
    let step: LiveCard.Step
    let rest: Rest?
    let clock: Clock?
    let reminder: Reminder?

    fileprivate init(_ card: LiveCard, _ taps: [LiveTap]) {
      var steps = card.steps
      var rest = card.rest
      var clocks = steps.reduce(into: [String: Clock]()) { $0[$1.set] = Clock($1.clock) }
      var last = card.remind?.last
      for tap in taps {
        guard let at = steps.firstIndex(where: { $0.set == tap.set }) else { continue }
        // Else the app went on since, and its rest counts.
        if at == 0 || (rest?[0] ?? 0) <= tap.at { rest = tap.rest }
        switch tap.action {
        case "log", "done":
          steps.remove(at: at)
          last = max(last ?? tap.at, tap.at)
        case "pause":
          clocks[tap.set] = Clock(tap.clock)
        case "start" where clocks[tap.set]?.since == nil:
          clocks = clocks.mapValues { $0.paused(at: tap.at) }
          clocks[tap.set] = Clock(tap.clock)
        default:
          break
        }
      }
      let step = steps[0]
      let clock = step.kind == .cardio ? clocks[step.set] : nil
      let canRest = step.kind != .done && step.kind != .empty && clock?.since == nil
      self.card = card
      self.step = step
      self.clock = clock
      self.rest = canRest ? rest.map { Rest(start: $0[0], end: $0[1]) } : nil
      // Like quietSince in lib/domain/still_on.dart.
      let running = steps.compactMap { clocks[$0.set]?.since }.max()
      reminder = card.remind.map { words in
        let others = [running.map { $0 + words.cardio }, words.kept].compactMap { $0 }
        let since = others.reduce(last ?? card.startedAt) { max($0, $1) }
        return Reminder(words, since: since, last: last)
      }
    }

    func mode(_ now: Int) -> LiveMode {
      if step.kind == .done || step.kind == .empty { return .work }
      if clock?.since != nil { return .run }
      if let rest { return now < rest.end ? .rest : .over }
      return (clock?.elapsed ?? 0) > 0 ? .pause : .work
    }
  }

  /// A tap on `button` of a card that shows `set`. Nil if it does not count: the
  /// card was behind, or it hit what a tap just before had put there.
  func tap(_ button: String, set: String, at now: Int) -> LiveState? {
    guard let current = self.now, !set.isEmpty, set == current.step.set,
      !(quietUntil - Self.quiet..<quietUntil).contains(now)
    else { return nil }

    let step = current.step
    var seconds = step.seconds
    var rest: Rest?
    var clock = current.clock
    switch button {
    case "log":
      rest = step.rest > 0 ? Rest(start: now, end: now + step.rest * 1000) : nil
      clock = nil
    case "done":
      seconds = max(1, (clock?.at(now) ?? 0) / 1000)
      clock = nil
    case "extend":
      guard let old = current.rest else { return nil }
      rest = Rest(start: old.start, end: max(old.end, now) + Self.extensionTime)
    case "skip":
      break
    case "start":
      clock = Clock(elapsed: clock?.elapsed ?? 0, since: now)
    case "pause":
      clock = Clock(elapsed: clock?.at(now) ?? 0, since: nil)
    default:
      return nil
    }
    let tap = LiveTap(
      n: max(current.card.applied, taps.last?.n ?? 0) + 1,
      workout: current.card.workout,
      action: button,
      exercise: step.exercise,
      set: set,
      reps: step.reps,
      kg: step.kg,
      seconds: seconds,
      level: step.level,
      at: now,
      rest: rest.map { [$0.start, $0.end] },
      clock: clock.map { [$0.elapsed, $0.since] })
    return LiveState(
      json: json, taps: taps + [tap], quietUntil: button == "extend" ? 0 : now + Self.quiet)
  }
}
