import SwiftUI
import WidgetKit

/// The card on the lock screen. Everything fits into 160 points: the system
/// cuts what is higher.
struct LockCard: View {
  private let shown: Shown
  @Environment(\.isLuminanceReduced) private var isDimmed

  init(_ context: ActivityViewContext<WorkoutAttributes>) {
    var shown = Shown(context)
    shown.isHot = shown.isOver
    self.shown = shown
  }

  var body: some View {
    ViewThatFits(in: .horizontal) {
      card(nameLines: 1, gap: 10)
      card(nameLines: 2, gap: 8)
    }
    .padding(14)
    .frame(maxWidth: .infinity)
    .foregroundStyle(text)
    // Over the whole card: the tint below it is not quite the colour that was
    // asked for.
    .background(background)
    .activityBackgroundTint(isHot ? .hotTint : background)
    .activitySystemActionForegroundColor(isHot ? .ink : .white)
    .widgetURL(LiveTarget.workout.url)
  }

  private var isHot: Bool { shown.isHot && !isDimmed }
  private var background: Color { isDimmed ? .night : isHot ? .hot : .ink }
  private var text: Color { isDimmed ? .nightText : isHot ? .ink : .white }
  private var soft: Color { isDimmed ? .nightText : isHot ? .ink : .soft }

  private func card(nameLines: Int, gap: CGFloat) -> some View {
    VStack(alignment: .leading, spacing: gap) {
      header(nameLines: nameLines)
      if isDimmed, shown.mode == .rest, let end = shown.state.restEnd {
        Text("\(shown.attributes.restUntil) \(Text(end, style: .time))")
          .hero(34).minimumScaleFactor(0.6)
          .foregroundStyle(Color.nightHot)
          .frame(height: 44)
      } else {
        row
        shown.bar
      }
    }
  }

  // MARK: The upper half

  private func header(nameLines: Int) -> some View {
    HStack(alignment: .top, spacing: 10) {
      cover
      VStack(alignment: .leading, spacing: 1) {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
          Text(shown.state.title)
            .font(.archivo(17, 750))
            .lineLimit(nameLines)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
          right
        }
        if let goal = shown.face.goal, hasButtons {
          Text(goal).hero(22).minimumScaleFactor(0.7).frame(height: 25)
        } else if !shown.face.line.isEmpty {
          Text(shown.face.line).font(.archivo(15, 400)).foregroundStyle(soft).lineLimit(1)
        }
      }
      .frame(minHeight: 48)
    }
  }

  @ViewBuilder private var cover: some View {
    if let name = shown.state.cover, let folder = LiveCovers.folder,
      let image = UIImage(contentsOfFile: folder.appendingPathComponent(name).path)
    {
      Image(uiImage: image)
        .resizable()
        .frame(width: 48, height: 48)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay {
          RoundedRectangle(cornerRadius: 12.5, style: .continuous)
            .stroke(Color.hairline, lineWidth: 1).padding(-0.5)
        }
        .opacity(isDimmed ? 0.45 : 1)
        .accessibilityHidden(true)
    }
  }

  @ViewBuilder private var right: some View {
    if let word = shown.face.right {
      if shown.mode != .rest || hasButtons {
        Text(word)
          .font(.archivo(15, shown.isOver ? 750 : 500))
          .foregroundStyle(isNews ? text : soft)
          .fixedSize()
      }
    } else {
      // A time takes all the width it can get. On the dimmed screen it is
      // written with a word: "18 min".
      shown.workoutTime
        .font(.archivo(15, 500))
        .foregroundStyle(soft)
        .multilineTextAlignment(.trailing)
        .lineLimit(1)
        .frame(width: isDimmed ? 90 : 60, alignment: .trailing)
    }
  }

  /// "Next exercise" stands out, "Set 2 of 3" does not.
  private var isNews: Bool { shown.mode == .rest && shown.face.right != shown.face.line }

  // MARK: The lower half

  /// iOS 16 has no buttons in a Live Activity. The goal takes their place.
  private var hasButtons: Bool {
    if #available(iOS 17.0, *) { true } else { false }
  }

  private var row: some View {
    HStack(spacing: 8) {
      if !shown.isIdle {
        big
          // Without a width of its own, so that only the name decides whether
          // the card fits with one line.
          .frame(minWidth: 0, idealWidth: 0, maxWidth: .infinity, alignment: .leading)
      }
      if !isDimmed {
        if let goal = shown.face.goal, !hasButtons {
          Text(goal).hero(28).fixedSize()
        }
        Buttons(shown: shown)
      }
    }
    .frame(height: 44)
  }

  @ViewBuilder private var big: some View {
    if let goal = shown.face.big {
      Text(goal).hero(34).minimumScaleFactor(26 / 34)
    } else {
      shown.time.hero(48).minimumScaleFactor(0.5)
        .foregroundStyle(shown.mode == .rest ? Color.hot : text)
    }
  }
}
