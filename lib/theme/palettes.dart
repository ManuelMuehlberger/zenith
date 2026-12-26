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
}

/// The running workout.
// policy: allow-public-api redesign contract
abstract final class RunningPalette {
  /// The filling of a break, dark enough for white text.
  static const restFill = Color(0xFFB3380F);

  /// The open part of the current exercise in the progress line.
  static const openSets = Color(0xFFFFB9A6);
}

/// Plates, bar and the light on them.
// policy: allow-public-api redesign contract
abstract final class PlatePalette {
  static const _white = Color(0xFFFFFFFF);
  static const _ink = Color(0xFF141515);

  /// The plate and the number on it, heaviest first, in the order of the sizes
  /// in kg. The third one is only used for 15 kg.
  static const zenith = <(Color, Color)>[
    (Color(0xFF1E2020), _white),
    (Color(0xFFFF5330), _white),
    (Color(0xFFB92F0E), _white),
    (Color(0xFFFFB9A6), _ink),
    (Color(0xFF7F8683), _white),
    (Color(0xFFF6F7F5), _ink),
    (Color(0xFF4B5A58), _white),
  ];
  static const competition = <(Color, Color)>[
    (Color(0xFFC8202B), _white),
    (Color(0xFF1D58B4), _white),
    (Color(0xFFF2C230), _ink),
    (Color(0xFF2B8A4B), _white),
    (Color(0xFFF6F7F5), _ink),
    (Color(0xFF1E2020), _white),
    (Color(0xFFA9AEAB), _ink),
  ];
  static const iron = <(Color, Color)>[
    (_iron, _white),
    (_iron, _white),
    (_iron, _white),
    (_iron, _white),
    (_iron, _white),
    (_iron, _white),
    (_iron, _white),
  ];
  static const _iron = Color(0xFF2B2D2D);

  /// The parts of the solid pickers, and their shadows on the sheet and on each
  /// other.
  static const steel = Color(0xFFDFE3E0);
  static const solidDark = Color(0xFF1B1D1D);
  static const solidAccent = Color(0xFFFF5330);
  static const solidFrame = Color(0xFFC3C8C4);
  static const solidBoard = Color(0xFF8B928E);
  static const solidJoint = Color(0xFF5B615E);
  static const solidCushion = Color(0xFF2B2F2F);
  static const solidIdle = Color(0xFFD3D6D2);
  static const solidInk = Color(0xFF141515);
  static const solidTick = Color(0xFF9A9F9B);
  static const solidNumber = Color(0xFF5A5D5A);
  static const solidOwn = Color(0xFFB93414);
  static const solidShade = Color(0x33141515);
  static const solidContact = Color(0x59141515);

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

  /// The ring and the edge of a plate seen from the front, and its shadow.
  static const ringOnDark = Color(0x1FFFFFFF);
  static const ringOnLight = Color(0x12141515);
  static const faceEdge = Color(0x38141515);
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

  /// The gold piece of a great jump on the peach ground, and the tile under it
  /// in a mosaic (CO7).
  static const goldOnPeach = Color(0xFFDDB26A);
  static const goldTile = Color(0xFF141515);

  /// The light on a thread.
  static const strandLight = Color(0xFFFFFFFF);

  /// The ghost cover of a workout without exercises.
  static const ghostOpacity = 0.38;

  /// The hairline around a small cover.
  static const hairline = Color(0x2EFFFFFF);

  /// The fainter hairline around a large cover, which also has a shadow.
  static const largeHairline = Color(0x24FFFFFF);

  /// Darkens the screen for the empty places of a mosaic that is built up.
  static const emptyPlace = Color(0x26000000);
}

/// The colours of one time of day on a medal for workouts.
// policy: allow-public-api part of the medal component.
typedef MedalDay = ({Color rim, Color sky, Color sun, List<Color> hills});

/// The colours of the medals, before the light falls on them.
// policy: allow-public-api redesign contract
abstract final class MedalPalette {
  static const ink = Color(0xFF141515);
  static const paper = Color(0xFFFFFFFF);

  /// The card below a medal, a gradient of 160 degrees. Gold is CO7's.
  static const peachGround = [Color(0xFFFFDED3), Color(0xFFFAC0AD)];
  static const steelGround = [Color(0xFFE8EAE8), Color(0xFFBABFBB)];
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
  static const progress = Color(0xFF5A5D5A);
  static const track = Color(0xFFCDD0CB);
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

/// Marks in charts, calendars, rails and wheels.
// policy: allow-public-api redesign contract
abstract final class ChartPalette {
  /// The upright line at the chosen time of a workout.
  static const chosenTime = Color(0xFFFFB9A6);

  /// Dashed bars of an empty chart on orange.
  static const emptyOnOrange = Color(0xFFB06650);

  /// A bar before the chosen time span, and the older part of a line.
  static const bar = Color(0xFF2C2E2E);

  /// The stairs of an exercise, with white numbers on them, and the step of the
  /// chosen workout.
  static const stair = Color(0xFF1E2020);
  static const stairChosen = Color(0xFF4B2A20);

  /// Every second pleat of a time without the exercise, on orange.
  static const foldShade = Color(0xFFB92F0E);

  /// The stripes of a time without an entry on a white card, and every second
  /// pleat of it.
  static const foldLight = Color(0xFFDDE0DB);
  static const foldLightShade = Color(0xFFF4F5F3);

  /// The same on a dark card.
  static const foldNight = Color(0xFF3E4241);
  static const foldNightShade = Color(0xFF101111);

  /// How much a muscle did in one week or month, from nothing to the most.
  static const heat = [
    Color(0xFFE3E5E1),
    Color(0xFFB4B9B4),
    Color(0xFF737977),
    stair,
  ];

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

/// The card "Weight lifted": the water, its ripples and the sides of the
/// letters.
// policy: allow-public-api the card "Weight lifted".
abstract final class LiftedPalette {
  static const water = Color(0xFF151616);
  static const ripple = Color(0xFF262929);
  static const newest = Color(0xFF4A271D);

  /// The same beside the letters, where they are lit.
  static const rippleLit = Color(0xFF353A3A);
  static const newestLit = Color(0xFF7A3623);
  static const face = Color(0xFFFFFFFF);

  /// Where the soft edge of the light is taken from, only its alpha counts.
  static const mask = Color(0xFFFFFFFF);

  /// The layers of the sides, from the oldest part to the newest one.
  static const sides = [
    Color(0xFF43170D),
    Color(0xFF5F1E0E),
    Color(0xFF842810),
    Color(0xFFAA3313),
    Color(0xFFD54420),
    Color(0xFFFF5330),
  ];

  /// With fewer than five parts the tones are further apart.
  static const fewSides = [
    Color(0xFF5A1C0E),
    Color(0xFF8A2810),
    Color(0xFFC23A17),
    Color(0xFFFF5330),
  ];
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

  /// Around a gold mark on a dark ground, and below the gold circle on Home
  /// (CO7).
  static const goldGlow = [BoxShadow(color: Color(0x99F3D48E), blurRadius: 10)];
  static const goldCircle = [
    BoxShadow(color: Color(0x47B48228), offset: Offset(0, 2), blurRadius: 10),
  ];
  static const medal = [
    BoxShadow(color: Color(0x38141515), offset: Offset(0, 8), blurRadius: 16),
  ];
}

/// The sun and the mountain of everything since the first workout.
// policy: allow-public-api the card of "All".
abstract final class SunPalette {
  static const sky = Color(0xFFFFD3C6);

  /// The middle of the sun, its thin lines and the chosen span of the mountain.
  static const light = Color(0xFFFFFFFF);

  /// The pieces of the rings lie between this and [light].
  static const faint = Color(0xFFFFE4DB);
  static const picked = Color(0xFFFF5330);

  /// Layers of the mountain, from the bottom.
  static const layers = <Color>[
    Color(0xFF1E2020),
    Color(0xFFB92F0E),
    Color(0xFFFF5330),
    Color(0xFFFF9F87),
  ];

  /// The name on each layer.
  static const names = <Color>[
    Color(0xFFFFFFFF),
    Color(0xFFFFFFFF),
    Color(0xFF141515),
    Color(0xFF141515),
  ];
}

/// The mouths of the mood, on its orange card.
// policy: allow-public-api redesign contract
abstract final class MoodPalette {
  /// From 1 (Bad) to 5 (Great).
  static const mouths = [
    Color(0xFF141515),
    Color(0xFF7D1F08),
    Color(0xFFFF9C83),
    Color(0xFFFFD3C6),
    Color(0xFFFFFFFF),
  ];

  /// The line through the columns. Any darker it would look like the mouths of
  /// "Not great".
  static const line = Color(0xFF8F240A);

  /// Behind a chosen mood. Barely darker than the card, so that its words keep
  /// 4.5:1.
  static const chosen = Color(0xFFE8431F);

  /// A group that is as usual, and one with too few workouts.
  static const usual = Color(0xFFA3A7A2);
  static const tooFew = Color(0xFFC9CCC7);
}

/// The waves of strength and the hill behind them, on a flat dark card.
// policy: allow-public-api the strength card and page
abstract final class WavePalette {
  /// The card, and the edge that sets one wave off from the next.
  static const ground = Color(0xFF151616);

  /// Exercises that are not one of the shown waves, and all after the chosen
  /// day.
  static const faint = Color(0xFF343737);

  /// The waves of the page by the place in the order of their gains.
  static const ranked = [
    Color(0xFFFF5330),
    Color(0xFFFFFFFF),
    Color(0xFFC73E1A),
    Color(0xFFFFC4B2),
    Color(0xFF9A9E99),
  ];

  /// The waves of the card that are not among the ranked ones.
  static const others = [
    Color(0xFFF59C83),
    Color(0xFFFFFFFF),
    Color(0xFFFF5330),
    Color(0xFFFFD3C6),
    Color(0xFFC73E1A),
  ];

  /// The layers of the hill from its edge down, and after the chosen day.
  static const hill = [
    Color(0xFF8A2C15),
    Color(0xFF6B2411),
    Color(0xFF4E1C0E),
    Color(0xFF38150C),
    Color(0xFF251210),
  ];
  static const hillPast = [
    Color(0xFF262828),
    Color(0xFF232525),
    Color(0xFF202222),
    Color(0xFF1D1F1F),
    Color(0xFF1A1C1C),
  ];

  /// The mark of "Overall".
  static const overall = Color(0xFFA8371B);

  static const grid = Color(0xFF2C2E2E);
  static const startLine = Color(0xFF4A4D4D);
  static const label = Color(0xFFADB1AD);
  static const text = Color(0xFFFFFFFF);

  /// The chosen "Overall".
  static const chosen = Color(0xFF343737);

  /// A muscle from the least to the most gained.
  static const glow = [Color(0xFF8A2E18), Color(0xFFE2482A), Color(0xFFFFA58E)];

  /// A muscle from the least to the most lost: steel, so that a loss never
  /// looks like a small gain, and lighter than one without a value.
  static const loss = [Color(0xFF7F8A88), Color(0xFFB4BDBA), Color(0xFFF2F5F3)];
}

/// The colours a cover has where it fills a card of Home. The card is its
/// ground, so they differ from [CoverPalette.covers].
// policy: allow-public-api redesign contract
class CardLook {
  const CardLook({
    required this.flat,
    required this.ink,
    required this.art,
    required this.far,
    required this.near,
    required this.done,
    required this.now,
    required this.sun,
    required this.sea,
  });

  /// The one colour closest to the ground of the card.
  final Color flat;

  /// What [flat] is mixed with for shapes that are still to come.
  final Color ink;

  /// Exercise by exercise, starting again after the last.
  final List<Color> art;

  /// The most distant and the nearest hill.
  final Color far;
  final Color near;

  /// The sets that are done and the next one, seen close.
  final Color done;
  final Color now;
  final Color sun;

  /// The waves the cover sinks into and rises from, the nearest last.
  final List<Color> sea;
}

// policy: allow-public-api redesign contract
abstract final class CardArtPalette {
  /// In the order of `CoverColor`.
  static const looks = [
    CardLook(
      flat: Color(0xFFFF5330),
      ink: Color(0xFF141515),
      art: [
        Color(0xFF141515),
        Color(0xFFFFD3C6),
        Color(0xFFFFFFFF),
        Color(0xFFB92F0E),
      ],
      far: Color(0xFFFFB9A6),
      near: Color(0xFF7A1D06),
      done: Color(0xFF141515),
      now: Color(0xFFFFFFFF),
      sun: Color(0xFFFFFFFF),
      sea: [Color(0xFFC3735E), Color(0xFF9F4833), Color(0xFF7A1D06)],
    ),
    CardLook(
      flat: Color(0xFFFFD3C6),
      ink: Color(0xFF141515),
      art: [
        Color(0xFFFF5330),
        Color(0xFF141515),
        Color(0xFFFFFFFF),
        Color(0xFFB92F0E),
      ],
      far: Color(0xFFFF9F87),
      near: Color(0xFFB92F0E),
      done: Color(0xFFFF5330),
      now: Color(0xFFFFFFFF),
      sun: Color(0xFFFFFFFF),
      sea: [Color(0xFFE06D51), Color(0xFFCD4E30), Color(0xFFB92F0E)],
    ),
    CardLook(
      flat: Color(0xFFD3D7D3),
      ink: Color(0xFF141515),
      art: [
        Color(0xFFFF5330),
        Color(0xFF141515),
        Color(0xFFFFFFFF),
        Color(0xFF8D918C),
      ],
      far: Color(0xFF9BA09C),
      near: Color(0xFF2E3131),
      done: Color(0xFFFF5330),
      now: Color(0xFFFFFFFF),
      sun: Color(0xFFFFFFFF),
      sea: [Color(0xFF6A6E6C), Color(0xFF4D504F), Color(0xFF2E3131)],
    ),
    CardLook(
      flat: Color(0xFF242727),
      ink: Color(0xFFFFFFFF),
      art: [
        Color(0xFFFF5330),
        Color(0xFFFFD3C6),
        Color(0xFFB92F0E),
        Color(0xFFFFFFFF),
      ],
      far: Color(0xFFFFB9A6),
      near: Color(0xFF5A1505),
      done: Color(0xFFFF5330),
      now: Color(0xFFFFFFFF),
      sun: Color(0xFFFFFFFF),
      sea: [Color(0xFFB92F0E), Color(0xFF7A1D06), Color(0xFF4A1305)],
    ),
    CardLook(
      flat: Color(0xFFFFFFFF),
      ink: Color(0xFF141515),
      art: [
        Color(0xFFFF5330),
        Color(0xFF141515),
        Color(0xFFFFD3C6),
        Color(0xFFB92F0E),
      ],
      far: Color(0xFFFFD3C6),
      near: Color(0xFFFF5330),
      done: Color(0xFF141515),
      now: Color(0xFFFF5330),
      sun: Color(0xFFFF5330),
      sea: [Color(0xFFFF9982), Color(0xFFFF775A), Color(0xFFFF5330)],
    ),
  ];

  /// What a strand is darkened with at its edge.
  static const shade = Color(0xFF141515);
  static const light = Color(0xFFFFFFFF);

  /// The soft edge of a hill or a wave on the one behind it.
  static const edge = Color(0x38141515);
}
