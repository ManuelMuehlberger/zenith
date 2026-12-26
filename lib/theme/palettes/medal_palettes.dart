import 'package:material_ui/material_ui.dart';

/// The colours of one time of day on a medal for workouts.
// policy: allow-public-api part of the medal component.
typedef MedalDay = ({Color rim, Color sky, Color sun, List<Color> hills});

/// The colours of the medals, before the light falls on them.
// policy: allow-public-api redesign contract
abstract final class MedalPalette {
  static const ink = Color(0xFF141515);
  static const paper = Color(0xFFFFFFFF);

  /// The card below a medal, a gradient of 160 degrees. Gold is CO7's.
  // Moves to ZArt.
  static const peachGround = [Color(0xFFFFDED3), Color(0xFFFAC0AD)];
  // Moves to ZArt.
  static const steelGround = [Color(0xFFE8EAE8), Color(0xFFBABFBB)];
  // Moves to ZArt.
  static const goldGround = [Color(0xFFFCEFD2), Color(0xFFEED7A3)];

  /// New bests: the ground between the ripples and their tops.
  static const ripples = [Color(0xFFC93A18), Color(0xFFFF5330)];

  /// Weeks in a row: the rows of petals, from the outer one, by their number.
  static const petals = [
    [Color(0xFFA3A9A5)],
    [Color(0xFF7F8683), Color(0xFFC3C8C5)],
    [Color(0xFF59605D), Color(0xFF8B928E), Color(0xFFC9CDC9)],
    [
      Color(0xFF3A3F3D),
      Color(0xFF6F7673),
      Color(0xFFA3A9A5),
      Color(0xFFD5D8D4),
    ],
  ];
  static const flowerMiddle = Color(0xFFFF5330);

  /// Workouts: 1, 10, 25 and 50, then every 100 in turn.
  static const MedalDay dawn = (
    rim: Color(0xFFFFB9A6),
    sky: Color(0xFFFFE4DB),
    sun: paper,
    hills: [Color(0xFFB92F0E)],
  );
  static const MedalDay morning = (
    rim: Color(0xFFF7B5A2),
    sky: paper,
    sun: Color(0xFFFF5330),
    hills: [Color(0xFFFFB9A6), Color(0xFFB92F0E)],
  );
  static const MedalDay noon = (
    rim: Color(0xFFB9BEBA),
    sky: Color(0xFFE9EBE8),
    sun: Color(0xFFFF5330),
    hills: [Color(0xFFC3C8C5), Color(0xFF7F8683), Color(0xFF262929)],
  );
  static const MedalDay evening = (
    rim: Color(0xFFFF5330),
    sky: Color(0xFFFFD3C6),
    sun: paper,
    hills: [Color(0xFFFF9F87), Color(0xFFFF5330), Color(0xFF1E2020)],
  );
  static const List<MedalDay> hundreds = [
    (
      rim: Color(0xFF3A3D3D),
      sky: Color(0xFF1E2020),
      sun: goldSun,
      hills: [
        Color(0xFF5A5D5A),
        Color(0xFFB92F0E),
        Color(0xFF5E1D0D),
        Color(0xFF0E0F0F),
      ],
    ),
    (
      rim: Color(0xFFB92F0E),
      sky: Color(0xFFFF9F87),
      sun: goldSun,
      hills: [
        Color(0xFFFF7350),
        Color(0xFFFF5330),
        Color(0xFFB92F0E),
        Color(0xFF1E2020),
      ],
    ),
    (
      rim: Color(0xFF7F8683),
      sky: Color(0xFFC3C8C5),
      sun: goldSun,
      hills: [
        Color(0xFFE9EBE8),
        Color(0xFFA9AFAB),
        Color(0xFF59605D),
        Color(0xFF1E2020),
      ],
    ),
    (
      rim: Color(0xFF1E2020),
      sky: Color(0xFF5E1D0D),
      sun: goldSun,
      hills: [Color(0xFF8A2A10), Color(0xFFB92F0E), Color(0xFFFF5330), ink],
    ),
  ];

  /// The sun of every 100 workouts, the middle of every 52 weeks (CO7).
  static const goldSun = Color(0xFFE6BE78);
  static const goldMiddle = Color(0xFFDDB26A);

  /// Body weight: the darkest and the lightest face.
  static const steel = Color(0xFFC3C8C5);
  static const steelDark = Color(0xFF858D89);
  static const steelLight = Color(0xFFE9EDE9);

  /// Weight lifted, the only gold medal (CO7): ribbon and highlights.
  static const goldRibbon = [Color(0xFFDDAC58), Color(0xFFF8D892)];

  /// A medal that is not reached yet: reached and open stripes of its ring.
  // Moves to ZArt.
  static const progress = Color(0xFF5A5D5A);
  // Moves to ZArt.
  static const track = Color(0xFFCDD0CB);
}

/// The cards below the medals, and a medal that is not reached yet.
@immutable
// policy: allow-public-api a palette of ZArt.
class MedalTones {
  const MedalTones({
    required this.peachGround,
    required this.steelGround,
    required this.goldGround,
    required this.progress,
    required this.track,
  });

  static const light = MedalTones(
    peachGround: MedalPalette.peachGround,
    steelGround: MedalPalette.steelGround,
    goldGround: MedalPalette.goldGround,
    progress: MedalPalette.progress,
    track: MedalPalette.track,
  );

  static const dark = MedalTones(
    peachGround: [Color(0xFF55221A), Color(0xFF33130C)],
    steelGround: [Color(0xFF3E4442), Color(0xFF272B2A)],
    goldGround: [Color(0xFF5A4622), Color(0xFF3A2D15)],
    progress: Color(0xFFA6ABA6),
    track: Color(0xFF3C4040),
  );

  /// Gradients of 160 degrees.
  final List<Color> peachGround, steelGround, goldGround;

  /// Reached and open stripes of the ring.
  final Color progress, track;
}

/// The flat disc of the weekly goal and the light on it.
// policy: allow-public-api redesign contract
abstract final class DiscPalette {
  static const face = Color(0xFFFF5330);

  static const highlight = Color(0x8CFFFFFF);
  static const sheen = Color(0x57FFFFFF);
  static const sheenSoft = Color(0x47FFFFFF);
  static const shade = Color(0x4D000000);
  static const shadeSoft = Color(0x1F000000);

  /// The other steps of the light on the disc.
  static const glint = Color(0x42FFFFFF);
  static const rimLight = Color(0x4DFFFFFF);
  static const groove = Color(0x38000000);
  static const dusk = Color(0x1A000000);
}
