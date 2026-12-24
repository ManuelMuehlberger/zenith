import XCTest

@testable import Runner

/// The fixture is written by test/domain/live_taps_test.dart.
class LiveStateTests: XCTestCase {
  private struct Fixture: Decodable {
    struct Tap: Decodable {
      struct Then: Decodable {
        let mode: LiveMode
        let step: String
        let rest: [Int]?
        let clock: [Int?]?
      }

      let at: Int
      let action: String
      let set: String
      let counts: Bool
      let then: Then

      private enum CodingKeys: String, CodingKey { case at, action = "do", set, counts, then }
    }

    let taps: [Tap]
    let queue: [LiveTap]
    let left: [Int]
  }

  private var fixture: Fixture!
  private var card: [String: Any]!

  override func setUpWithError() throws {
    let file = URL(fileURLWithPath: #filePath)
      .appendingPathComponent("../../../test/fixtures/live_taps.json").standardized
    let data = try Data(contentsOf: file)
    fixture = try JSONDecoder().decode(Fixture.self, from: data)
    let all = try JSONSerialization.jsonObject(with: data) as? [String: Any]
    card = all?["card"] as? [String: Any]
  }

  private func json(_ changes: [String: Any] = [:]) throws -> String {
    let changed = card.merging(changes) { $1 }
    return String(decoding: try JSONSerialization.data(withJSONObject: changed), as: UTF8.self)
  }

  /// Written and read, like by a process that ends in between.
  private func restarted(_ state: LiveState) throws -> LiveState {
    try JSONDecoder().decode(LiveState.self, from: JSONEncoder().encode(state))
  }

  private func played(_ check: (LiveState, Fixture.Tap, Bool) throws -> Void = { _, _, _ in }) throws
    -> LiveState
  {
    var state = LiveState(try json())
    for tap in fixture.taps {
      let next = state.tap(tap.action, set: tap.set, at: tap.at)
      state = try restarted(next ?? state)
      try check(state, tap, next != nil)
    }
    return state
  }

  func testCountsTapsLikeTheApp() throws {
    _ = try played { state, tap, counts in
      let now = try XCTUnwrap(state.now)
      XCTAssertEqual(counts, tap.counts, "\(tap)")
      XCTAssertEqual(now.mode(tap.at), tap.then.mode, "\(tap)")
      XCTAssertEqual(now.step.set, tap.then.step, "\(tap)")
      XCTAssertEqual(now.rest.map { [$0.start, $0.end] }, tap.then.rest, "\(tap)")
      XCTAssertEqual(now.clock.map { [$0.elapsed, $0.since] }, tap.then.clock, "\(tap)")
    }
  }

  func testKeepsWhatTheAppHasToStore() throws {
    XCTAssertEqual(try played().taps, fixture.queue)
  }

  func testDropsOnlyWhatTheAppHasStored() throws {
    let state = try played()
    XCTAssertEqual(state.with(try json(["applied": 9])).taps.map(\.n), fixture.left)
    XCTAssertTrue(state.with(try json(["applied": 9, "workout": "other"])).taps.isEmpty)
  }

  func testAClockThatIsSetBackDoesNotBlockTheButtons() throws {
    let at = 1_780_000_000_000
    let state = try XCTUnwrap(LiveState(try json()).tap("log", set: "bench-1", at: at))
    XCTAssertNil(state.tap("skip", set: "bench-2", at: at + 100))
    let skipped = try XCTUnwrap(state.tap("skip", set: "bench-2", at: at - 3_600_000))
    XCTAssertEqual(skipped.now?.mode(at), .work)
  }

  func testKeepsTheTapsOfACardThatAnotherVersionWrote() throws {
    let state = try played()
    var file = try XCTUnwrap(
      JSONSerialization.jsonObject(with: JSONEncoder().encode(state)) as? [String: Any])
    file["json"] = try json(["v": 0, "steps": "something else"])
    let old = try JSONDecoder().decode(
      LiveState.self, from: JSONSerialization.data(withJSONObject: file))

    XCTAssertNil(old.now)
    XCTAssertEqual(old.taps, state.taps)
    XCTAssertNotNil(old.with(try json()).now)
  }

  /// The system refuses more than 4 KB.
  @available(iOS 16.2, *)
  func testEveryStateIsSmall() throws {
    _ = try played { state, tap, _ in
      let content = WorkoutAttributes.ContentState(try XCTUnwrap(state.now), at: tap.at)
      XCTAssertLessThan(try JSONEncoder().encode(content).count, 2048)
    }
  }
}
