import 'package:material_ui/material_ui.dart';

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

  /// [gradient] at the angle of [steel], which stays the same on a card of any
  /// proportions.
  LinearGradient gradientLike(LinearGradient steel) => LinearGradient(
    begin: steel.begin,
    end: steel.end,
    colors: gradient!.colors,
    transform: steel.transform,
  );
}

/// The tables of `plan.html`. Every list is in the order of `CoverColor`:
/// orange, peach, steel, night, white.
// policy: allow-public-api redesign contract
abstract final class CoverPalette {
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

/// The cards that show a cover. The pictures themselves never change.
@immutable
// policy: allow-public-api a palette of ZArt.
class CoverTones {
  const CoverTones({
    required this.looks,
    required this.alwaysRing,
    required this.onEveryCard,
  });

  static const light = CoverTones(
    looks: [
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
    ],
    alwaysRing: false,
    onEveryCard: false,
  );

  static const dark = CoverTones(
    looks: [
      CoverLook(
        background: Color(0xFFFF5330),
        ink: Color(0xFF141515),
        sub: Color(0xFF141515),
        plate: Color(0xFF2C2E2E),
        line: Color(0x38141515),
      ),
      CoverLook(
        background: Color(0xFF45190F),
        ink: Color(0xFFFFD3C6),
        sub: Color(0xFFDDB0A2),
        plate: Color(0xFFFF5330),
        line: Color(0x2EFFD3C6),
      ),
      CoverLook(
        background: Color(0xFF464D4B),
        gradient: LinearGradient(
          begin: Alignment(-0.34, -0.94),
          end: Alignment(0.34, 0.94),
          colors: [Color(0xFF464D4B), Color(0xFF2E3332)],
        ),
        ink: Color(0xFFF4F5F2),
        sub: Color(0xFFD0D4D0),
        plate: Color(0xFFFF5330),
        line: Color(0x2EFFFFFF),
      ),
      CoverLook(
        background: Color(0xFF1A1C1C),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF1A1C1C), Color(0xFF0A0B0B)],
        ),
        ink: Color(0xFFF4F5F2),
        sub: Color(0xFFB4B8B4),
        plate: Color(0xFFFF5330),
        line: Color(0x2EFFFFFF),
      ),
      CoverLook(
        background: Color(0xFF3C4140),
        ink: Color(0xFFF4F5F2),
        sub: Color(0xFFC2C6C1),
        plate: Color(0xFFC4C8C3),
        line: Color(0x2EFFFFFF),
      ),
    ],
    alwaysRing: true,
    onEveryCard: true,
  );

  /// In the order of `CoverColor`.
  final List<CoverLook> looks;

  /// Whether every cover has [CoverPalette.hairline], because a black one would
  /// melt into a dark card.
  final bool alwaysRing;

  /// Whether each card of a workout has its look as the ground. In light the
  /// cards of Home, Progress and History have the surface of a topic, which is
  /// the same to the eye. In dark the two would be apart.
  final bool onEveryCard;

  /// The ground of a card for a workout with this `CoverColor`. Null where the
  /// surface stays.
  CoverLook? cardOf(Enum? workout) =>
      workout != null && onEveryCard ? looks[workout.index] : null;
}
