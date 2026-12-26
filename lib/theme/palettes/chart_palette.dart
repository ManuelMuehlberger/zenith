import 'package:material_ui/material_ui.dart';

/// Marks in charts, calendars, rails and wheels.
// policy: allow-public-api redesign contract
abstract final class ChartPalette {
  /// The upright line at the chosen time of a workout.
  static const chosenTime = Color(0xFFFFB9A6);

  /// Dashed bars of an empty chart on orange.
  static const emptyOnOrange = Color(0xFFB06650);

  /// A bar before the chosen time span, and the older part of a line.
  // Moves to ZArt.
  static const bar = Color(0xFF2C2E2E);

  /// The stairs of an exercise, with white numbers on them, and the step of the
  /// chosen workout.
  static const stair = Color(0xFF1E2020);
  static const stairChosen = Color(0xFF4B2A20);

  /// Every second pleat of a time without the exercise, on orange.
  static const foldShade = Color(0xFFB92F0E);

  /// The stripes of a time without an entry on a white card, and every second
  /// pleat of it.
  // Moves to ZArt.
  static const foldLight = Color(0xFFDDE0DB);
  // Moves to ZArt.
  static const foldLightShade = Color(0xFFF4F5F3);

  /// How much a muscle did in one week or month, from nothing to the most.
  // Moves to ZArt.
  static const heat = [
    Color(0xFFE3E5E1),
    Color(0xFFB4B9B4),
    Color(0xFF737977),
    stair,
  ];

  /// The usual amount behind bars.
  // Moves to ZArt.
  static const band = Color(0xB8FFFFFF);

  /// The usual amount in a gauge, and the other lines of a split chart.
  // Moves to ZArt.
  static const usual = Color(0xFFADB1AD);

  /// Light on the marker of a gauge.
  static const markerLight = Color(0x61FFFFFF);
  static const markerShade = Color(0x5C000000);

  /// The glow of a line on a dark card.
  static const lineGlow = Color(0xA6FFFFFF);

  /// The track behind the dots of body weight.
  // Moves to ZArt.
  static const track = Color(0xFFE4E6E2);

  /// A day without a workout in the dot months, and one still to come.
  // Moves to ZArt.
  static const dotOff = Color(0xFF626664);
  // Moves to ZArt.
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
  // Moves to ZArt.
  static const dialOff = Color(0xFFC9CCC7);

  /// The rail beside a running workout.
  static const rail = Color(0xFF6C706C);

  /// The values above and below the current one in a number wheel.
  // Moves to ZArt.
  static const wheelNeighbour = Color(0xFF6B6F6C);

  /// The last time values of the open exercise.
  static const lastTime = Color(0xFFD5D8D4);
}

/// Marks in charts, calendars and wheels.
@immutable
// policy: allow-public-api a palette of ZArt.
class ChartTones {
  const ChartTones({
    required this.bar,
    required this.barOnPeach,
    required this.barOnOrange,
    required this.onBar,
    required this.onBarOnOrange,
    required this.onChosenBar,
    required this.foldLight,
    required this.foldLightShade,
    required this.heat,
    required this.band,
    required this.usual,
    required this.track,
    required this.dotOff,
    required this.dotAhead,
    required this.dialOff,
    required this.wheelNeighbour,
  });

  static const light = ChartTones(
    bar: ChartPalette.bar,
    barOnPeach: ChartPalette.bar,
    barOnOrange: ChartPalette.bar,
    onBar: Color(0xFFFFFFFF),
    onBarOnOrange: Color(0xFFFFFFFF),
    onChosenBar: Color(0xFF141515),
    foldLight: ChartPalette.foldLight,
    foldLightShade: ChartPalette.foldLightShade,
    heat: ChartPalette.heat,
    band: ChartPalette.band,
    usual: ChartPalette.usual,
    track: ChartPalette.track,
    dotOff: ChartPalette.dotOff,
    dotAhead: ChartPalette.dotAhead,
    dialOff: ChartPalette.dialOff,
    wheelNeighbour: ChartPalette.wheelNeighbour,
  );

  static const dark = ChartTones(
    bar: Color(0xFFC4C8C3),
    barOnPeach: Color(0xFFDDA898),
    barOnOrange: Color(0xFF2C2E2E),
    onBar: Color(0xFF141515),
    onBarOnOrange: Color(0xFFFFFFFF),
    onChosenBar: Color(0xFF141515),
    foldLight: Color(0xFF2B2E2E),
    foldLightShade: Color(0xFF232626),
    heat: [
      Color(0xFF2C3030),
      Color(0xFF5A605E),
      Color(0xFF9AA09C),
      Color(0xFFF4F5F2),
    ],
    band: Color(0x2EFFD3C6),
    usual: Color(0xFF7C827E),
    track: Color(0xFF363A3A),
    dotOff: Color(0xFF5F6361),
    dotAhead: Color(0xFF343838),
    dialOff: Color(0xFF4A4E4C),
    wheelNeighbour: Color(0xFF8E938F),
  );

  /// A bar before the chosen time span, by the card it stands on, and lines on
  /// a white card.
  final Color bar, barOnPeach, barOnOrange;

  /// The number on [bar] or [barOnPeach], on [barOnOrange], and on a chosen
  /// bar. One above a bar that is too short has the text colour of the card.
  final Color onBar, onBarOnOrange, onChosenBar;

  /// The stripes of a time without an entry on a card, and every second pleat.
  final Color foldLight, foldLightShade;

  /// How much a muscle did in one week or month, from nothing to the most.
  final List<Color> heat;

  /// The usual amount behind bars, on peach.
  final Color band;

  /// The usual amount in a gauge, and the other lines of a split chart.
  final Color usual;

  /// The track of a gauge.
  final Color track;

  /// A day without a workout in the dot months, and one still to come.
  final Color dotOff, dotAhead;

  /// An open tick of the average workout time.
  final Color dialOff;

  /// The values beside the current one on a scale.
  final Color wheelNeighbour;
}
