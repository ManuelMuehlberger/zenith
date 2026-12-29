import 'package:material_ui/material_ui.dart';

/// The card "Weight lifted": the water, its ripples and the sides of the
/// letters.
// policy: allow-public-api the card "Weight lifted".
abstract final class LiftedPalette {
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

  /// The blocks of the page, from the legs up: the face, then the sides from
  /// the face down.
  static const blocks = [
    [
      Color(0xFFFFFFFF),
      Color(0xFFFF5330),
      Color(0xFFD54420),
      Color(0xFFAA3313),
    ],
    [
      Color(0xFFB92F0E),
      Color(0xFF842810),
      Color(0xFF5F1E0E),
      Color(0xFF43170D),
    ],
    [
      Color(0xFFFF5330),
      Color(0xFFAA3313),
      Color(0xFF842810),
      Color(0xFF5F1E0E),
    ],
    [
      Color(0xFFFFC3B1),
      Color(0xFFFF5330),
      Color(0xFFD54420),
      Color(0xFFAA3313),
    ],
  ];

  /// What the other blocks sink into behind a chosen one.
  static const behind = Color(0xFF3A1D15);

  /// The words on the water, and those below the wall.
  static const words = Color(0xFFFFFFFF);
  static const softWords = Color(0xFFC9CCC7);
}

/// The ground of "Weight lifted".
@immutable
// policy: allow-public-api a palette of ZArt.
class LiftedTones {
  const LiftedTones({required this.water, required this.ripple});

  static const light = LiftedTones(
    water: Color(0xFF151616),
    ripple: Color(0xFF262929),
  );

  static const dark = LiftedTones(
    water: Color(0xFF1A1C1C),
    ripple: Color(0xFF2C3030),
  );

  final Color water, ripple;
}

/// The sun and the mountain of everything since the first workout.
// policy: allow-public-api the card of "All".
abstract final class SunPalette {
  /// The middle of the sun, its thin lines and the chosen span of the mountain.
  static const light = Color(0xFFFFFFFF);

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

/// The sky of the sun, and the darkest pieces of its rings.
@immutable
// policy: allow-public-api a palette of ZArt.
class SunTones {
  const SunTones({required this.sky, required this.faint});

  static const light = SunTones(
    sky: Color(0xFFFFD3C6),
    faint: Color(0xFFFFE4DB),
  );

  static const dark = SunTones(
    sky: Color(0xFF45190F),
    faint: Color(0xFFFFC4B2),
  );

  final Color sky, faint;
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
}

/// A group of moods that is as usual, and one with too few workouts.
@immutable
// policy: allow-public-api a palette of ZArt.
class MoodTones {
  const MoodTones({required this.usual, required this.tooFew});

  static const light = MoodTones(
    usual: Color(0xFFA3A7A2),
    tooFew: Color(0xFFC9CCC7),
  );

  static const dark = MoodTones(
    usual: Color(0xFF7C827E),
    tooFew: Color(0xFF4A4E4C),
  );

  final Color usual, tooFew;
}

/// The waves of strength and the hill behind them, on a flat dark card.
// policy: allow-public-api the strength card and page
abstract final class WavePalette {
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

  /// The stripes of the hill folded over a long break, and the shade of every
  /// second pleat.
  static const fold = Color(0xFFC93A14);
  static const foldShade = Color(0x4DB92F0E);

  /// The mark of "Overall".
  static const overall = Color(0xFFA8371B);

  static const startLine = Color(0xFF4A4D4D);
  static const label = Color(0xFFADB1AD);
  static const text = Color(0xFFFFFFFF);

  /// A muscle from the least to the most gained.
  static const glow = [Color(0xFF8A2E18), Color(0xFFE2482A), Color(0xFFFFA58E)];

  /// A muscle from the least to the most lost: steel, so that a loss never
  /// looks like a small gain, and lighter than one without a value.
  static const loss = [Color(0xFF7F8A88), Color(0xFFB4BDBA), Color(0xFFF2F5F3)];
}

/// What lies behind the waves of strength.
@immutable
// policy: allow-public-api a palette of ZArt.
class WaveTones {
  const WaveTones({
    required this.ground,
    required this.faint,
    required this.grid,
    required this.hillPast,
    required this.chosen,
  });

  static const light = WaveTones(
    ground: Color(0xFF151616),
    faint: Color(0xFF343737),
    grid: Color(0xFF2C2E2E),
    hillPast: [
      Color(0xFF262828),
      Color(0xFF232525),
      Color(0xFF202222),
      Color(0xFF1D1F1F),
      Color(0xFF1A1C1C),
    ],
    chosen: Color(0xFF343737),
  );

  static const dark = WaveTones(
    ground: Color(0xFF1C1E1E),
    faint: Color(0xFF3D4141),
    grid: Color(0xFF323535),
    hillPast: [
      Color(0xFF2C2F2F),
      Color(0xFF292C2C),
      Color(0xFF262929),
      Color(0xFF232626),
      Color(0xFF202222),
    ],
    chosen: Color(0xFF3E4343),
  );

  /// The card, and the edge that sets one wave off from the next.
  final Color ground;

  /// Exercises that are not one of the shown waves, and all after the chosen
  /// day.
  final Color faint;
  final Color grid;

  /// The layers of the hill after the chosen day.
  final List<Color> hillPast;

  /// The chosen "Overall".
  final Color chosen;
}

/// The growth rings of Strength over 7 days, see 9.7.
// policy: allow-public-api the rings of the strength page and its card.
abstract final class RingPalette {
  /// The earlier rings from the oldest to the newest.
  static const tones = [
    Color(0xFF2F1610),
    Color(0xFF451D12),
    Color(0xFF5C2413),
    Color(0xFF752C16),
    Color(0xFF8F3519),
    Color(0xFFAB3F1C),
    Color(0xFFC84A20),
  ];

  /// The average of the last 8 weeks.
  static const average = Color(0xFFFFFFFF);

  /// The same circle before there is an average.
  static const firstLine = Color(0xFF565C59);

  static const openDot = Color(0xFFA6ABA6);
  static const name = Color(0xFFFFFFFF);
  static const nameUntrained = Color(0xFF8B918D);

  /// The words below the headline.
  static const note = Color(0xFFC3C7C2);
}

/// The ground of the rings: the card, the gaps between rings and the dents.
@immutable
// policy: allow-public-api a palette of ZArt.
class RingTones {
  const RingTones({required this.ground});

  static const light = RingTones(ground: Color(0xFF1A1C1C));
  static const dark = RingTones(ground: Color(0xFF1F2222));

  final Color ground;
}
