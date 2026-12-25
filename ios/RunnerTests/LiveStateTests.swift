import XCTest

@testable import Runner

/// The fixture is written by test/domain/live_taps_test.dart.
class LiveStateTests: XCTestCase {
  /// Cards of the app, the taps on them, and what each tap leads to.
  private struct Fixture: Decodable {
    struct Then: Decodable {
      let mode: LiveMode
      let step: String
      let rest: [Int]?
      let clock: [Int?]?
      let remind: [Int?]?
    }

    struct Tap: Decodable {
      let at: Int
      let action: String
      let set: String
      let counts: Bool
      let then: Then

      private enum CodingKeys: String, CodingKey { case at, action = "do", set, counts, then }
    }

    struct Next: Decodable {
      let left: [Int]
      let at: Int
      let then: Then
    }

    let name: String
    let taps: [Tap]
    let queue: [LiveTap]
    let next: Next
  }

  private var fixtures: [Fixture]!
  private var cards: [(first: [String: Any], next: [String: Any])]!

  override func setUpWithError() throws {
    let file = URL(fileURLWithPath: #filePath)
      .appendingPathComponent("../../../test/fixtures/live_taps.json").standardized
    let data = try Data(contentsOf: file)
    fixtures = try JSONDecoder().decode([Fixture].self, from: data)
    let all = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [[String: Any]])
    cards = try all.map {
      let next = try XCTUnwrap($0["next"] as? [String: Any])
      return (
        try XCTUnwrap($0["card"] as? [String: Any]), try XCTUnwrap(next["card"] as? [String: Any])
      )
    }
  }

  private func json(_ card: [String: Any], _ changes: [String: Any] = [:]) throws -> String {
    let changed = card.merging(changes) { $1 }
    return String(decoding: try JSONSerialization.data(withJSONObject: changed), as: UTF8.self)
  }

  /// Written and read, like by a process that ends in between.
  private func restarted(_ state: LiveState) throws -> LiveState {
    try JSONDecoder().decode(LiveState.self, from: JSONEncoder().encode(state))
  }

  private func played(
    _ index: Int = 0, _ check: (LiveState, Fixture.Tap, Bool) throws -> Void = { _, _, _ in }
  ) throws -> LiveState {
    var state = LiveState(try json(cards[index].first))
    for tap in fixtures[index].taps {
      let next = state.tap(tap.action, set: tap.set, at: tap.at)
      state = try restarted(next ?? state)
      try check(state, tap, next != nil)
    }
    return state
  }

  private func expect(_ state: LiveState, at time: Int, _ then: Fixture.Then, _ place: String) throws {
    let now = try XCTUnwrap(state.now, place)
    XCTAssertEqual(now.mode(time), then.mode, place)
    XCTAssertEqual(now.step.set, then.step, place)
    XCTAssertEqual(now.rest.map { [$0.start, $0.end] }, then.rest, place)
    XCTAssertEqual(now.clock.map { [$0.elapsed, $0.since] }, then.clock, place)
    XCTAssertEqual(now.reminder.map { [$0.at, $0.last] }, then.remind, place)
  }

  func testCountsTapsLikeTheApp() throws {
    for (index, fixture) in fixtures.enumerated() {
      _ = try played(index) { state, tap, counts in
        XCTAssertEqual(counts, tap.counts, "\(fixture.name): \(tap)")
        try expect(state, at: tap.at, tap.then, "\(fixture.name): \(tap)")
      }
    }
  }

  func testKeepsWhatTheAppHasToStore() throws {
    for (index, fixture) in fixtures.enumerated() {
      XCTAssertEqual(try played(index).taps, fixture.queue, fixture.name)
    }
  }

  func testPutsWhatTheAppHasNotStoredOnTheNextCard() throws {
    for (index, fixture) in fixtures.enumerated() {
      let state = try played(index).with(try json(cards[index].next))
      XCTAssertEqual(state.taps.map(\.n), fixture.next.left, fixture.name)
      try expect(state, at: fixture.next.at, fixture.next.then, fixture.name)
    }
    XCTAssertTrue(
      try played().with(json(cards[0].next, ["workout": "other"])).taps.isEmpty)
  }

  func testIgnoresACardWithoutWhatItNeeds() throws {
    let card = cards[0].first
    let steps = try XCTUnwrap(card["steps"] as? [[String: Any]])
    var twoEnds = steps
    twoEnds[0]["set"] = ""
    var badClock = steps
    badClock[2]["clock"] = [NSNull(), 5]
    var noWork = steps
    noWork[0]["faces"] = [String: Any]()
    let broken: [[String: Any]] = [
      ["steps": [Any]()], ["steps": Array(steps.dropLast())], ["steps": twoEnds], ["steps": badClock],
      ["steps": noWork], ["rest": [1]], ["v": 2],
    ]
    for changes in broken {
      XCTAssertNil(LiveState(try json(card, changes)).now, "\(changes.keys)")
      XCTAssertNotNil(LiveState(try json(card)).with(try json(card, changes)).now)
    }
  }

  @available(iOS 16.2, *)
  func testAStepWithoutTheFaceOfItsModeShowsTheUsualOne() throws {
    let card = cards[0].first
    var steps = try XCTUnwrap(card["steps"] as? [[String: Any]])
    let faces = try XCTUnwrap(steps[1]["faces"] as? [String: Any])
    steps[1]["faces"] = ["work": try XCTUnwrap(faces["work"])]
    let at = 1_780_000_000_000
    let state = LiveState(try json(card, ["steps": steps])).tap("log", set: "bench-1", at: at)
    let now = try XCTUnwrap(state?.now)

    XCTAssertEqual(now.mode(at), .rest)
    XCTAssertEqual(WorkoutAttributes.ContentState(now, at: at).face, now.step.faces.work)
  }

  func testTheReminderNamesTheTimeOfTheLastSet() throws {
    let utc = try XCTUnwrap(TimeZone(identifier: "UTC"))
    let at = 1_780_000_000_000
    let state = LiveState(try json(cards[0].first))
    let none = try XCTUnwrap(state.now?.reminder)
    let logged = try XCTUnwrap(state.tap("log", set: "bench-1", at: at)?.now?.reminder)

    XCTAssertEqual(none.title, "Push day is still running")
    XCTAssertEqual(none.text(in: utc), "Nothing logged yet.")
    XCTAssertEqual(logged.text(in: utc), "Last set at 20:26. Finish it or keep going.")
    XCTAssertEqual(logged.at, at + 3_600_000)
  }

  func testAClockThatIsSetBackDoesNotBlockTheButtons() throws {
    let at = 1_780_000_000_000
    let state = try XCTUnwrap(LiveState(try json(cards[0].first)).tap("log", set: "bench-1", at: at))
    XCTAssertNil(state.tap("skip", set: "bench-2", at: at + 100))
    let skipped = try XCTUnwrap(state.tap("skip", set: "bench-2", at: at - 3_600_000))
    XCTAssertEqual(skipped.now?.mode(at), .work)
  }

  func testKeepsTheTapsOfACardThatAnotherVersionWrote() throws {
    let state = try played()
    var file = try XCTUnwrap(
      JSONSerialization.jsonObject(with: JSONEncoder().encode(state)) as? [String: Any])
    file["json"] = try json(cards[0].first, ["v": 0, "steps": "something else"])
    let old = try JSONDecoder().decode(
      LiveState.self, from: JSONSerialization.data(withJSONObject: file))

    XCTAssertNil(old.now)
    XCTAssertEqual(old.taps, state.taps)
    XCTAssertNotNil(old.with(try json(cards[0].first)).now)
  }

  /// The system refuses more than 4 KB.
  @available(iOS 16.2, *)
  func testEveryStateIsSmall() throws {
    for index in fixtures.indices {
      _ = try played(index) { state, tap, _ in
        let content = WorkoutAttributes.ContentState(try XCTUnwrap(state.now), at: tap.at)
        XCTAssertLessThan(try JSONEncoder().encode(content).count, 2048)
      }
    }
  }
}
