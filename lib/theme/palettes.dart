import 'package:material_ui/material_ui.dart';

/// Colours of the drawings: figure, covers, plates, medals and their light and
/// shadow. Colours of the interface are roles in `ZColors`.

/// The muscle figure.
// policy: allow-public-api redesign contract
abstract final class FigurePalette {
  /// Tones of the amounts, by share of the largest group.
  static const none = Color(0xFFCDD0CB);
  static const light = Color(0xFFF7B5A2);
  static const medium = Color(0xFFFF6A48);
  static const strong = Color(0xFFC4320F);

  /// Roles of a muscle in an exercise.
  static const main = Color(0xFFFF5330);
  static const helper = Color(0xFFF7B5A2);

  static const noneOnDark = Color(0xFF4A4D4D);

  /// The parts that are never coloured.
  static const body = Color(0xFFE3E5E1);
  static const detail = Color(0xFFD3D6D1);
  static const hair = Color(0xFFA9ADA8);
  static const ponytail = Color(0xFF979C96);
  static const bodyOnDark = Color(0xFF353838);
  static const detailOnDark = Color(0xFF414545);
  static const hairOnDark = Color(0xFF5E6262);
  static const ponytailOnDark = Color(0xFF6F7474);

  /// Around a main muscle on a dark card.
  static const glowOnDark = Color(0x8CFF5330);

  /// The line around the silhouette, the colour of the surface behind it.
  static const edge = Color(0xFFFFFFFF);
  static const edgeOnDark = Color(0xFF1B1D1D);
}

/// Plates, bar and the light on them.
// policy: allow-public-api redesign contract
abstract final class PlatePalette {
  /// Weight and colour of each plate, heaviest first.
  static const kg = <(double, Color)>[
    (25, Color(0xFFC9301A)),
    (20, Color(0xFFFF5330)),
    (10, Color(0xFF4B5A58)),
    (5, Color(0xFFE8E9E6)),
    (2.5, Color(0xFF8C918E)),
    (1.25, Color(0xFFC3C7C4)),
  ];

  /// The same colours in the same order of size.
  static const lb = <(double, Color)>[
    (45, Color(0xFFC9301A)),
    (35, Color(0xFFFF5330)),
    (25, Color(0xFF4B5A58)),
    (10, Color(0xFFE8E9E6)),
    (5, Color(0xFF8C918E)),
    (2.5, Color(0xFFC3C7C4)),
  ];

  /// Text on the two dark plates.
  static const textOnDark = Color(0xFFFFFFFF);

  /// Text on all others.
  static const textOnLight = Color(0xFF141515);

  /// The plates of the bar on Home.
  static const viewDark = Color(0xFF2C2E2E);
  static const viewAccent = Color(0xFFFF5330);
  static const viewSmall = Color(0xFFF1F2F0);
  static const viewSmallest = Color(0xFFC6CAC7);

  /// Sleeve and shaft, top to bottom with [metalStops].
  static const metal = [
    Color(0xFFF4F5F3),
    Color(0xFFA9ADAA),
    Color(0xFF6B6F6C),
  ];
  static const metalStops = [0.0, 0.45, 1.0];

  /// Light over a plate seen from the side, top to bottom with [shineStops].
  static const shine = [
    Color(0x61FFFFFF),
    Color(0x00FFFFFF),
    Color(0x00000000),
    Color(0x6B000000),
  ];
  static const shineStops = [0.0, 0.14, 0.72, 1.0];

  /// The ring on a plate seen from the front.
  static const ringDark = Color(0x47000000);
  static const ringSoft = Color(0x0F000000);
  static const ringLight = Color(0x38FFFFFF);
}

/// A background, its text and its details, for one cover colour.
@immutable
// policy: allow-public-api redesign contract
class CoverLook {
  const CoverLook({
    required this.background,
    required this.ink,
    required this.sub,
    required this.plate,
    required this.line,
    this.gradient,
  });

  /// The solid colour, or the first stop of [gradient].
  final Color background;
  final LinearGradient? gradient;
  final Color ink;
  final Color sub;
  final Color plate;
  final Color line;
}

/// The tables of `plan.html`. Every list is in the order of `CoverColor`:
/// orange, peach, steel, night, white.
// policy: allow-public-api redesign contract
abstract final class CoverPalette {
  /// `LOOK`: cards that show a cover.
  static const looks = [
    CoverLook(
      background: Color(0xFFFF5330),
      ink: Color(0xFF141515),
      sub: Color(0xFF141515),
      plate: Color(0xFF2C2E2E),
      line: Color(0x38141515),
    ),
    CoverLook(
      background: Color(0xFFFFD3C6),
      ink: Color(0xFF141515),
      sub: Color(0xFF434646),
      plate: Color(0xFFFF5330),
      line: Color(0x29141515),
    ),
    CoverLook(
      background: Color(0xFFE9EBE8),
      gradient: LinearGradient(
        begin: Alignment(-0.34, -0.94),
        end: Alignment(0.34, 0.94),
        colors: [Color(0xFFE9EBE8), Color(0xFFB9BEBA)],
      ),
      ink: Color(0xFF141515),
      sub: Color(0xFF343737),
      plate: Color(0xFFFF5330),
      line: Color(0x2E141515),
    ),
    CoverLook(
      background: Color(0xFF2E3131),
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFF2E3131), Color(0xFF171818)],
      ),
      ink: Color(0xFFFFFFFF),
      sub: Color(0xFFC9CCC7),
      plate: Color(0xFFFF5330),
      line: Color(0x33FFFFFF),
    ),
    CoverLook(
      background: Color(0xFFFFFFFF),
      ink: Color(0xFF141515),
      sub: Color(0xFF5A5D5A),
      plate: Color(0xFF2C2E2E),
      line: Color(0xFFD5D7D2),
    ),
  ];

  /// `COVER`: the background, then four colours for the exercises.
  static const covers = [
    [
      Color(0xFF141515),
      Color(0xFFFF5330),
      Color(0xFFFFD3C6),
      Color(0xFFFFFFFF),
      Color(0xFFB92F0E),
    ],
    [
      Color(0xFFFF5330),
      Color(0xFF141515),
      Color(0xFFFFD3C6),
      Color(0xFFFFFFFF),
      Color(0xFFB92F0E),
    ],
    [
      Color(0xFF141515),
      Color(0xFFFF5330),
      Color(0xFFE9EBE8),
      Color(0xFF8D918C),
      Color(0xFFFFD3C6),
    ],
    [
      Color(0xFFFF5330),
      Color(0xFF141515),
      Color(0xFFFFFFFF),
      Color(0xFFFFD3C6),
      Color(0xFF8A2309),
    ],
    [
      Color(0xFFFFD3C6),
      Color(0xFFFF5330),
      Color(0xFF141515),
      Color(0xFFFFFFFF),
      Color(0xFFB92F0E),
    ],
  ];

  /// `TILE`: background and shape of the mosaic tiles of each exercise.
  static const tiles = [
    [
      (Color(0xFF141515), Color(0xFFFF5330)),
      (Color(0xFFFFD3C6), Color(0xFF141515)),
      (Color(0xFFB92F0E), Color(0xFFFFD3C6)),
      (Color(0xFFFFFFFF), Color(0xFFFF5330)),
    ],
    [
      (Color(0xFFFF5330), Color(0xFFFFD3C6)),
      (Color(0xFF141515), Color(0xFFFF5330)),
      (Color(0xFFFFFFFF), Color(0xFFFF5330)),
      (Color(0xFFF59C83), Color(0xFF141515)),
    ],
    [
      (Color(0xFF141515), Color(0xFFE9EBE8)),
      (Color(0xFFFF5330), Color(0xFF141515)),
      (Color(0xFFFFFFFF), Color(0xFF141515)),
      (Color(0xFF8D918C), Color(0xFFFFFFFF)),
    ],
    [
      (Color(0xFFFF5330), Color(0xFF171818)),
      (Color(0xFFFFFFFF), Color(0xFF171818)),
      (Color(0xFF434646), Color(0xFFFF5330)),
      (Color(0xFFFFD3C6), Color(0xFF171818)),
    ],
    [
      (Color(0xFF141515), Color(0xFFFFFFFF)),
      (Color(0xFFD5D7D2), Color(0xFF141515)),
      (Color(0xFFFF5330), Color(0xFFFFFFFF)),
      (Color(0xFF434646), Color(0xFFD5D7D2)),
    ],
  ];

  /// Horizon style: the most distant and the nearest hill. Hills between
  /// them are mixed.
  static const horizonFar = [
    Color(0xFFFF5330),
    Color(0xFFFFD3C6),
    Color(0xFF8D918C),
    Color(0xFFFFD3C6),
    Color(0xFFFF5330),
  ];
  static const horizonNear = [
    Color(0xFF4A1407),
    Color(0xFF4A1407),
    Color(0xFF2C2E2E),
    Color(0xFF4A1407),
    Color(0xFF4A1407),
  ];

  /// Where peach hills turn over to the nearest colour.
  static const horizonMiddle = Color(0xFFD8401F);

  /// The ghost cover of a workout without exercises.
  static const ghostOpacity = 0.38;

  /// The hairline around a small cover.
  static const hairline = Color(0x2EFFFFFF);

  /// The fainter hairline around a large cover, which also has a shadow.
  static const largeHairline = Color(0x24FFFFFF);

  /// Darkens the screen for the empty places of a mosaic that is built up.
  static const emptyPlace = Color(0x26000000);
}

/// The disc of a medal and the light on it.
// policy: allow-public-api redesign contract
abstract final class MedalPalette {
  static const record = Color(0xFFFF5330);
  static const onRecord = Color(0xFF141515);
  static const weeks = Color(0xFFC3C8C5);
  static const onWeeks = Color(0xFF141515);
  static const workouts = Color(0xFF3A3E3E);
  static const onWorkouts = Color(0xFFFFFFFF);

  /// The edge seen when a medal turns.
  static const rim = Color(0xFF8D918E);
  static const rimEnd = Color(0xFF5F6360);

  /// An open medal: the reached part and the rest of the ring.
  static const progress = Color(0xFF5A5D5A);
  static const track = Color(0xFFD5D7D2);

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

  /// Under dark numbers and above white ones, so that they look pressed in.
  static const embossLight = Color(0x59FFFFFF);
  static const embossDark = Color(0x99000000);
}

/// Marks in charts, calendars, rails and wheels.
// policy: allow-public-api redesign contract
abstract final class ChartPalette {
  /// Dashed bars of an empty chart on orange.
  static const emptyOnOrange = Color(0xFFB06650);

  /// A bar before the chosen time span, and the older part of a line.
  static const bar = Color(0xFF2C2E2E);

  /// The usual amount behind bars.
  static const band = Color(0xB8FFFFFF);

  /// The usual amount in a gauge, and the other lines of a split chart.
  static const usual = Color(0xFFADB1AD);

  /// Light on the marker of a gauge.
  static const markerLight = Color(0x61FFFFFF);
  static const markerShade = Color(0x5C000000);

  /// The glow of a line on a dark card.
  static const lineGlow = Color(0xA6FFFFFF);

  /// The track behind the dots of body weight.
  static const track = Color(0xFFE4E6E2);

  /// A day without a workout in the dot months, and one still to come.
  static const dotOff = Color(0xFF626664);
  static const dotAhead = Color(0xFF333636);

  /// A trained day in the dot months and its two glows.
  static const dotOn = Color(0xFFFFFFFF);
  static const dotGlow = Color(0xD9FFFFFF);
  static const dotHalo = Color(0x6BFFFFFF);

  /// The same for today, in orange.
  static const todayGlow = Color(0xF2FF5330);
  static const todayHalo = Color(0x8CFF5330);

  /// Behind the month names of the open calendar.
  static const calendarTrack = Color(0xFF0C0D0D);

  /// Days of the calendar that are not in a shown month.
  static const dayOutside = Color(0xFF6B6F6C);

  /// An open tick of the average workout time.
  static const dialOff = Color(0xFFC9CCC7);

  /// The rail beside a running workout.
  static const rail = Color(0xFF6C706C);

  /// The values above and below the current one in a number wheel.
  static const wheelNeighbour = Color(0xFF6B6F6C);

  /// The last time values of the open exercise.
  static const lastTime = Color(0xFFD5D8D4);
}

/// The only shadows of the app (SZ2).
// policy: allow-public-api redesign contract
abstract final class ZShadows {
  static const header = [
    BoxShadow(color: Color(0x14141515), offset: Offset(0, 2), blurRadius: 10),
  ];
  static const note = [
    BoxShadow(color: Color(0x4D141515), offset: Offset(0, 8), blurRadius: 24),
  ];
  static const largeCover = [
    BoxShadow(color: Color(0x3D141515), offset: Offset(0, 8), blurRadius: 18),
  ];
  static const stackedCard = [
    BoxShadow(color: Color(0x24141515), offset: Offset(0, -3), blurRadius: 14),
  ];
  static const folderPocket = [
    BoxShadow(color: Color(0x2E141515), offset: Offset(0, -4), blurRadius: 14),
  ];
  static const medal = [
    BoxShadow(color: Color(0x38141515), offset: Offset(0, 8), blurRadius: 16),
  ];
}
