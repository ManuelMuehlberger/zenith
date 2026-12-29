import 'package:material_ui/material_ui.dart';

import 'zenith_colors.dart';

// policy: allow-public-api the colours are one of the tokens.
export 'zenith_colors.dart';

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

  /// A muscle around the growth rings. Its weight says more, see there.
  static const ringName = TextStyle(
    fontFamily: _family,
    fontSize: 14,
    height: 1.25,
    letterSpacing: 0,
  );

  /// The sentences beside the picture of the rings, and their marked words.
  static const explain = TextStyle(
    fontFamily: _family,
    fontVariations: [FontVariation('wght', 400)],
    fontSize: 16,
    height: 1.25,
    letterSpacing: 0,
  );
  static const marked = TextStyle(fontVariations: [FontVariation('wght', 750)]);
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

  /// The small picture of the growth rings.
  static const double pictureCorner = 24;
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

  /// The name of the running workout turning into the way back.
  static const wayBack = Duration(milliseconds: 260);

  /// How long buttons that changed under the finger ignore taps.
  static const tapGuard = Duration(milliseconds: 500);
  static const card = Duration(milliseconds: 320);

  /// The strength waves: a view giving way to the other, a change of what
  /// they show and the way back from an earlier day.
  static const waveTurn = Duration(milliseconds: 360);
  static const waveMorph = Duration(milliseconds: 480);
  static const waveReturn = Duration(milliseconds: 320);

  /// The growth rings open from the middle, each one a little after the one
  /// inside it.
  static const ringGrows = Duration(milliseconds: 600);
  static const ringStagger = Duration(milliseconds: 45);
  static const ringCurve = Cubic(.2, .85, .25, 1);

  /// A card that becomes its page, and the way back.
  static const cardOpens = Duration(milliseconds: 620);
  static const cardCloses = Duration(milliseconds: 460);
  static const cardStagger = Duration(milliseconds: 50);

  /// The page "Weight lifted": the wall that turns into the hill, and a chosen
  /// block.
  static const sunrise = Duration(milliseconds: 1100);
  static const ripple = Duration(milliseconds: 620);

  /// The chart of the body weight on the way to another timeframe, and the card
  /// below it.
  static const zoom = Duration(milliseconds: 900);
  static const glide = Cubic(.45, .05, .25, 1);
  static const drop = Duration(milliseconds: 350);

  /// How long a wheel that has faded still takes a finger that comes back for
  /// a second flick.
  static const linger = Duration(milliseconds: 600);

  /// The body of the Volume tile going from one view to another.
  static const bodyGlide = Duration(milliseconds: 800);
  static const folder = Duration(milliseconds: 420);

  /// How long a workout or folder is held until it can be carried, and how
  /// long it waits over a closed folder until that opens.
  static const lift = Duration(milliseconds: 350);
  static const folderWaits = Duration(milliseconds: 750);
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
