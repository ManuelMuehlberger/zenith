import SwiftUI
import WidgetKit

@main
struct LiveCardBundle: WidgetBundle {
  var body: some Widget { LiveCard() }
}

/// The running workout on the lock screen and in the Dynamic Island. The app
/// decides what it says, see lib/domain/live_card.dart.
struct LiveCard: Widget {
  var body: some WidgetConfiguration {
    ActivityConfiguration(for: WorkoutAttributes.self) { context in
      LockCard(context)
    } dynamicIsland: { context in
      let shown = Shown(context)
      return DynamicIsland {
        DynamicIslandExpandedRegion(.leading) { IslandCorner(shown: shown, isLeading: true) }
        DynamicIslandExpandedRegion(.trailing) { IslandCorner(shown: shown, isLeading: false) }
        DynamicIslandExpandedRegion(.bottom) { IslandBody(shown: shown) }
      } compactLeading: {
        Text(shown.face.lead).island(15).padding(.leading, 6)
      } compactTrailing: {
        IslandTime(shown: shown, size: 15).padding(.trailing, 6)
      } minimal: {
        IslandDot(shown: shown)
      }
      .keylineTint(.hot)
      .widgetURL(LiveTarget.workout.url)
    }
  }
}

extension View {
  fileprivate func island(_ size: CGFloat) -> some View {
    font(.archivo(size, 750, width: 90)).lineLimit(1).minimumScaleFactor(0.7)
  }
}

/// The word or the time on the right of the compact island.
private struct IslandTime: View {
  let shown: Shown
  let size: CGFloat

  var body: some View {
    Group {
      if let short = shown.face.short {
        Text(short)
      } else if shown.isIdle {
        shown.workoutTime
      } else {
        shown.time
      }
    }
    .island(size)
    .multilineTextAlignment(.trailing)
    .foregroundStyle(shown.isOver || shown.mode == .rest ? Color.hot : .white)
    // The system gives a time all the width it can get.
    .frame(maxWidth: 46, alignment: .trailing)
  }
}

/// All that is left when another app is in the island as well.
private struct IslandDot: View {
  let shown: Shown

  var body: some View {
    if let dot = shown.face.dot {
      Text(dot).font(.archivo(15, 750)).foregroundStyle(Color.ink)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.hot, in: Circle())
    } else {
      IslandTime(shown: shown, size: 14).multilineTextAlignment(.center)
    }
  }
}

/// Beside the camera, when the island is open.
private struct IslandCorner: View {
  let shown: Shown
  let isLeading: Bool

  var body: some View {
    Group {
      if isLeading {
        // "Paused, goal 10 min" does not fit beside the camera.
        Text(shown.mode == .pause ? shown.face.lead : shown.face.line).foregroundStyle(Color.soft)
      } else if shown.isOver, let right = shown.face.right {
        Text(right).foregroundStyle(Color.hot)
      } else if let goal = shown.face.goal {
        Text(goal)
      } else {
        shown.workoutTime.foregroundStyle(Color.soft).multilineTextAlignment(.trailing)
      }
    }
    .font(.archivo(15, 650))
    .lineLimit(1)
    .minimumScaleFactor(0.7)
    .frame(width: 98, height: 28, alignment: isLeading ? .leading : .trailing)
    .padding(.horizontal, 6)
  }
}

private struct IslandBody: View {
  let shown: Shown

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      Text(shown.state.title).font(.archivo(17, 750)).lineLimit(1).padding(.horizontal, 6)
      HStack(spacing: 8) {
        if !shown.isIdle {
          Group {
            if let big = shown.face.big {
              Text(big).hero(30)
            } else {
              shown.time.hero(48).foregroundStyle(shown.mode == .rest ? Color.hot : .white)
            }
          }
          .minimumScaleFactor(0.5)
          .frame(maxWidth: .infinity, alignment: .leading)
          .padding(.leading, 6)
        }
        Buttons(shown: shown)
      }
      .frame(height: 46)
      .padding(.top, shown.isIdle ? 8 : 2)
      // Lower, the round corner of the island would cut its ends.
      shown.bar.padding(.horizontal, 6).padding(.top, 8).padding(.bottom, 5)
    }
  }
}
