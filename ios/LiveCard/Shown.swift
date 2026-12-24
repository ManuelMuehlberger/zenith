import SwiftUI
import WidgetKit

/// What the card shows right now, with the pieces that both the lock screen and
/// the Dynamic Island are made of.
struct Shown {
  let attributes: WorkoutAttributes
  let state: WorkoutAttributes.ContentState
  let mode: LiveMode
  let face: LiveFace

  init(_ context: ActivityViewContext<WorkoutAttributes>) {
    attributes = context.attributes
    state = context.state
    // The system draws the card anew when the rest ends, sometimes late.
    if let over = state.over, let end = state.restEnd, context.isStale || end <= .now {
      mode = .over
      face = over
    } else {
      mode = state.mode
      face = state.face
    }
  }

  var isOver: Bool { mode == .over }

  /// Whether the card is orange. Not on the island, which is always black.
  var isHot = false

  /// The large time: of the rest, or of the cardio clock. It counts by itself.
  @ViewBuilder var time: some View {
    if mode == .rest, let start = state.restStart, let end = state.restEnd {
      Text(timerInterval: start...max(start, end), countsDown: true)
    } else if let since = state.runningSince {
      Text(since - state.elapsed, style: .timer)
    } else {
      Text(Self.clock(state.elapsed))
    }
  }

  var workoutTime: some View { Text(attributes.startedAt, style: .timer) }

  /// Whether the workout itself is at its end, or at its very beginning.
  var isIdle: Bool { state.set.isEmpty }

  private static func clock(_ seconds: Double) -> String {
    let all = Int(seconds)
    let (hours, minutes, rest) = (all / 3600, all / 60 % 60, all % 60)
    return hours > 0
      ? String(format: "%d:%02d:%02d", hours, minutes, rest) : String(format: "%d:%02d", minutes, rest)
  }

  /// What is left of the rest, or how much of the cardio goal is reached.
  @ViewBuilder var bar: some View {
    if face.bar {
      Group {
        if mode == .rest, let start = state.restStart, let end = state.restEnd {
          ProgressView(timerInterval: start...max(start, end), countsDown: true) {} currentValueLabel: {}
        } else if let since = state.runningSince {
          let start = since - state.elapsed
          ProgressView(timerInterval: start...(start + state.goalSeconds), countsDown: false) {
          } currentValueLabel: {
          }
        } else {
          ProgressView(value: min(1, state.elapsed / state.goalSeconds))
        }
      }
      .progressViewStyle(.linear)
      .tint(.hot)
      .frame(height: 4)
      // The track of the system alone is hardly visible.
      .background(Color.white.opacity(0.1), in: Capsule())
    }
  }
}
