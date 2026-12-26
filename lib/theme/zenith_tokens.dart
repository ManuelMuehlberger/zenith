import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Colours by role. Widgets never name a colour value. A dark set can be
/// added later without touching a screen.
@immutable
// policy: allow-public-api redesign contract
class ZColors extends ThemeExtension<ZColors> {
  const ZColors({
    required this.page,
    required this.card,
    required this.ink,
    required this.inkSoft,
    required this.line,
    required this.accent,
    required this.onAccent,
    required this.peach,
    required this.onPeachSoft,
    required this.steel,
    required this.onSteelSoft,
    required this.gold,
    required this.onGoldSoft,
    required this.goldMark,
    required this.night,
    required this.onNight,
    required this.onNightSoft,
    required this.training,
    required this.trainingRaised,
    required this.nightRaised,
    required this.noteButton,
    required this.folder,
    required this.switchOff,
    required this.grabber,
    required this.dashed,
    required this.danger,
    required this.backdrop,
    required this.selected,
    required this.onSelected,
  });

  static const light = ZColors(
    page: Color(0xFFEFF0ED),
    card: Color(0xFFFFFFFF),
    ink: Color(0xFF141515),
    inkSoft: Color(0xFF5A5D5A),
    line: Color(0xFFD5D7D2),
    accent: Color(0xFFFF5330),
    onAccent: Color(0xFF141515),
    peach: Color(0xFFFFD3C6),
    onPeachSoft: Color(0xFF434646),
    steel: LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [Color(0xFFE9EBE8), Color(0xFFB9BEBA)],
      transform: _SteelAngle(),
    ),
    onSteelSoft: Color(0xFF343737),
    gold: LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [Color(0xFFFCEFD2), Color(0xFFEED7A3)],
      transform: _SteelAngle(),
    ),
    onGoldSoft: Color(0xFF343737),
    goldMark: Color(0xFFF3D48E),
    night: LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [Color(0xFF262929), Color(0xFF131414)],
      stops: [0, 0.7],
    ),
    onNight: Color(0xFFFFFFFF),
    onNightSoft: Color(0xFFADB1AD),
    training: Color(0xFF141515),
    trainingRaised: Color(0xFF2C2E2E),
    nightRaised: Color(0xFF3A3D3D),
    noteButton: Color(0xFF434646),
    folder: Color(0xFFD9DBD7),
    switchOff: Color(0xFF7A7E7B),
    grabber: Color(0xFFC4C7C2),
    dashed: Color(0xFF8D918C),
    danger: Color(0xFFB3260A),
    backdrop: Color(0x80000000),
    selected: Color(0xFF141515),
    onSelected: Color(0xFFFFFFFF),
  );

  final Color page, card, ink, inkSoft, line, accent, onAccent, peach;
  final Color onPeachSoft, onSteelSoft, onNight, onNightSoft;
  final Color training, trainingRaised, nightRaised, noteButton, folder;
  final Color switchOff, grabber, dashed, danger, backdrop;
  final Color selected, onSelected;
  final Color goldMark, onGoldSoft;
  final LinearGradient steel, night, gold;

  @override
  ZColors copyWith() => this;

  @override
  ZColors lerp(ZColors? other, double t) => t < 0.5 ? this : other ?? this;
}

/// Turns a top to bottom gradient into the 160° of the design, which does not
/// depend on the proportions of the card the way alignments do.
class _SteelAngle extends GradientTransform {
  const _SteelAngle();

  static const double _turn = 20 * math.pi / 180;

  @override
  Matrix4 transform(Rect bounds, {TextDirection? textDirection}) {
    final length =
        bounds.width * math.sin(_turn) + bounds.height * math.cos(_turn);
    final scale = length / bounds.height;
    return Matrix4.translationValues(bounds.center.dx, bounds.center.dy, 0)
      ..rotateZ(-_turn)
      ..scaleByDouble(scale, scale, 1, 1)
      ..translateByDouble(-bounds.center.dx, -bounds.center.dy, 0, 1);
  }
}

/// Text by role. Archivo, one variable font. Each role sets its letter spacing,
/// because Material adds its own where there is none.
// policy: allow-public-api redesign contract
abstract final class ZText {
  static const _wide = [FontVariation('wdth', 118), FontVariation('wght', 800)];
  static const _family = 'Archivo';

  /// The large time of a break.
  static const clock = TextStyle(
    fontFamily: _family,
    fontVariations: _wide,
    fontSize: 72,
    height: 1,
    letterSpacing: -2.88,
  );

  static const number = TextStyle(
    fontFamily: _family,
    fontVariations: _wide,
    fontSize: 40,
    height: 1,
    letterSpacing: -0.8,
  );

  /// A word behind [number], as in "76 kg max". It names its width, or it takes
  /// on the one of the number.
  static const numberWord = TextStyle(
    fontFamily: _family,
    fontVariations: [FontVariation('wdth', 100), FontVariation('wght', 650)],
    fontSize: 20,
    height: 1,
    letterSpacing: 0,
    wordSpacing: 4,
  );

  /// The block letters of "Weight lifted", which are part of a picture and are
  /// scaled with it.
  static const lifted = TextStyle(
    fontFamily: _family,
    fontVariations: [FontVariation('wdth', 100), FontVariation('wght', 900)],
    fontSize: 92,
    height: 1,
    letterSpacing: -2.76,
  );

  /// The weight lifted since the first workout.
  static const total = TextStyle(
    fontFamily: _family,
    fontVariations: _wide,
    fontSize: 34,
    height: 1.05,
    letterSpacing: -0.68,
  );
  static const title = TextStyle(
    fontFamily: _family,
    fontVariations: _wide,
    fontSize: 28,
    height: 1.1,
    letterSpacing: -0.56,
  );
  static const heading = TextStyle(
    fontFamily: _family,
    fontVariations: _wide,
    fontSize: 22,
    height: 1.15,
    letterSpacing: -0.44,
  );
  static const label = TextStyle(
    fontFamily: _family,
    fontVariations: [FontVariation('wght', 750)],
    fontSize: 17,
    height: 1.25,
    letterSpacing: 0,
  );
  static const name = TextStyle(
    fontFamily: _family,
    fontVariations: [FontVariation('wght', 650)],
    fontSize: 17,
    height: 1.25,
    letterSpacing: 0,
  );
  static const body = TextStyle(
    fontFamily: _family,
    fontVariations: [FontVariation('wght', 400)],
    fontSize: 17,
    height: 1.25,
    letterSpacing: 0,
  );
  static const small = TextStyle(
    fontFamily: _family,
    fontVariations: [FontVariation('wght', 400)],
    fontSize: 15,
    height: 1.25,
    letterSpacing: 0,
  );
  static const smallStrong = TextStyle(
    fontFamily: _family,
    fontVariations: [FontVariation('wght', 650)],
    fontSize: 15,
    height: 1.25,
    letterSpacing: 0,
  );
  static const tiny = TextStyle(
    fontFamily: _family,
    fontVariations: [FontVariation('wght', 400)],
    fontSize: 13,
    height: 1.25,
    letterSpacing: 0,
  );
}

// policy: allow-public-api redesign contract
abstract final class ZSize {
  static const double margin = 12;
  static const double gap = 10;
  static const double cardPadding = 18;
  static const double tilePadding = 16;
  static const double header = 68;
  static const double workoutHeader = 60;
  static const double tabBar = 80;
  static const double runningBar = 76;
  static const double button = 56;
  static const double headerButton = 48;
  static const double touch = 44;
  static const double cardCorner = 28;
  static const double fieldCorner = 16;
  static const double iconCorner = 12;
  static const double trainingCorner = 20;
  static const double rowWithPicture = 68;
  static const double row = 52;
  static const double coverInRow = 48;
  static const double coverOnHome = 56;
  static const double coverOnPlan = 116;
  static const double maxContentWidth = 480;
}

// policy: allow-public-api redesign contract
abstract final class ZMotion {
  static const press = Duration(milliseconds: 120);
  static const note = Duration(milliseconds: 220);
  static const page = Duration(milliseconds: 240);
  static const sheet = Duration(milliseconds: 250);
  static const fold = Duration(milliseconds: 280);

  /// How long buttons that changed under the finger ignore taps.
  static const tapGuard = Duration(milliseconds: 500);
  static const card = Duration(milliseconds: 320);

  /// The strength waves: a view giving way to the other, a change of what
  /// they show and the way back from an earlier day.
  static const waveTurn = Duration(milliseconds: 360);
  static const waveMorph = Duration(milliseconds: 480);
  static const waveReturn = Duration(milliseconds: 320);

  /// A card that becomes its page, and the way back.
  static const cardOpens = Duration(milliseconds: 620);
  static const cardCloses = Duration(milliseconds: 460);
  static const cardStagger = Duration(milliseconds: 50);

  /// The chart of the body weight on the way to another timeframe, and the card
  /// below it.
  static const zoom = Duration(milliseconds: 900);
  static const glide = Cubic(.45, .05, .25, 1);
  static const drop = Duration(milliseconds: 350);

  /// The body of the Volume tile going from one view to another.
  static const bodyGlide = Duration(milliseconds: 800);
  static const folder = Duration(milliseconds: 420);
  static const coverShrink = Duration(milliseconds: 600);

  /// The cover of the first workout after a break comes up from the sea.
  static const coverRises = Duration(milliseconds: 900);
  static const settle = Cubic(.2, .9, .3, 1);
  static const overshoot = Cubic(.3, 1.4, .6, 1);

  /// True when the phone asks for less motion. Then show the end state.
  static bool calm(BuildContext context) =>
      MediaQuery.disableAnimationsOf(context);
}

// policy: allow-public-api redesign contract
extension ZenithContext on BuildContext {
  ZColors get z => Theme.of(this).extension<ZColors>()!;
}
