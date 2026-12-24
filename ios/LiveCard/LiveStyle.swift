import AppIntents
import SwiftUI
import UIKit

/// The colours and letters of docs/DESIGN.md, as far as the card needs them.
extension Color {
  static let hot = Color(rgb: 0xFF5330)
  static let ink = Color(rgb: 0x141515)
  static let raised = Color(rgb: 0x2C2E2E)
  static let soft = Color(rgb: 0xADB1AD)
  static let hairline = Color.white.opacity(0.18)

  /// For the dimmed screen of an iPhone that is always on.
  static let night = Color(rgb: 0x0B0C0C)
  static let nightText = Color(rgb: 0xA9ACA9)
  static let nightHot = Color(rgb: 0xC4472C)

  /// The system adds red to the tint of the card. This comes out as `hot`.
  static let hotTint = Color(rgb: 0xFF7350)

  private init(rgb: Int) {
    self.init(
      red: Double(rgb >> 16) / 255, green: Double(rgb >> 8 & 0xFF) / 255, blue: Double(rgb & 0xFF) / 255)
  }
}

extension Font {
  /// Archivo with figures of one width. The size does not follow the text size
  /// of the phone: the system cuts a card that grows.
  static func archivo(_ size: CGFloat, _ weight: Int, width: Int = 100) -> Font {
    let axes = [0x7767_6874: weight, 0x7764_7468: width]  // wght, wdth
    let descriptor = UIFontDescriptor(fontAttributes: [
      .name: "Archivo",
      UIFontDescriptor.AttributeName(rawValue: kCTFontVariationAttribute as String): axes,
    ])
    return Font(UIFont(descriptor: descriptor, size: size)).monospacedDigit()
  }
}

extension View {
  /// The large letters: wide and heavy.
  func hero(_ size: CGFloat) -> some View {
    font(.archivo(size, 800, width: 118)).tracking(size * -0.02).lineLimit(1)
  }
}

struct Pill: ButtonStyle {
  let look: LiveFace.Button.Look

  /// On the orange card the orange button is black.
  var isOnHot = false

  func makeBody(configuration: Configuration) -> some View { Pill.shape(configuration.label, look, isOnHot) }

  static func shape(_ label: some View, _ look: LiveFace.Button.Look, _ isOnHot: Bool) -> some View {
    let (fill, text): (Color, Color) =
      switch look {
      case .main: isOnHot ? (.ink, .white) : (.hot, .ink)
      case .quiet: (.raised, .white)
      case .light: (.white, .ink)
      }
    return label
      .font(.archivo(17, 750))
      .foregroundStyle(text)
      .lineLimit(1)
      .frame(maxWidth: .infinity)
      .frame(height: 44)
      .background(fill, in: Capsule())
  }
}

/// The buttons of a face. Alone, "Log set 2" is wider; what opens the app takes
/// the whole row.
struct Buttons: View {
  let shown: Shown

  var body: some View {
    ForEach(shown.face.buttons, id: \.action) { button in
      if let target = Self.targets[button.action] {
        Link(destination: target.url) { Pill.shape(Text(button.label), button.look, shown.isHot) }
      } else if #available(iOS 17.0, *) {
        Button(button.label, intent: LiveIntent(button: button.action, set: shown.state.set))
          .buttonStyle(Pill(look: button.look, isOnHot: shown.isHot))
          .frame(width: shown.face.buttons.count > 1 ? 84 : 122)
      }
    }
  }

  private static let targets: [String: LiveTarget] = ["finish": .finish, "add": .addExercise]
}
