import 'package:material_ui/material_ui.dart';

/// The running workout.
// policy: allow-public-api redesign contract
abstract final class RunningPalette {
  /// The filling of a break, dark enough for white text.
  static const restFill = Color(0xFFB3380F);
}

/// The running workout.
@immutable
// policy: allow-public-api a palette of ZArt.
class RunningTones {
  const RunningTones({
    required this.openSets,
    required this.laterSets,
    required this.openMark,
    required this.wheelBand,
    required this.coverTints,
    required this.restInk,
  });

  static const light = RunningTones(
    openSets: Color(0xFFFFB9A6),
    laterSets: Color(0x26141515),
    openMark: Color(0xFF6C706C),
    wheelBand: Color(0xFFEFF0ED),
    coverTints: [_warmLight, _warmLight, _coolLight, _coolLight, _warmLight],
    // The orange of `accent` is too light on a tint.
    restInk: RunningPalette.restFill,
  );

  static const dark = RunningTones(
    openSets: Color(0xFF6B2C1C),
    laterSets: Color(0x2EFFFFFF),
    openMark: Color(0xFF868B87),
    wheelBand: Color(0xFFE2E4E0),
    coverTints: [_warmDark, _warmDark, _coolDark, _coolDark, _warmDark],
    restInk: Color(0xFFFF5330),
  );

  /// The warm tint is `peach` of its set.
  static const _warmLight = Color(0xFFFFD3C6);
  static const _warmDark = Color(0xFF45190F);
  static const _coolLight = Color(0xFFD3D6D2);
  static const _coolDark = Color(0xFF3B3F3F);

  /// The open part of the current exercise in the progress line.
  final Color openSets;

  /// The open part of all others in it, seen through, as it lies on a tint.
  final Color laterSets;

  /// The ring around the number of a set that is still to come.
  final Color openMark;

  /// Behind the value in the middle of the number wheel, which stays white.
  final Color wheelBand;

  /// The colour of the cover of a running workout, which fades into its bar and
  /// into the top of its page. In the order of `CoverColor`.
  final List<Color> coverTints;

  /// The time of a break on the bar, where it lies on a tint.
  final Color restInk;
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
    // The small ones are grey: the lighter the plate, the lighter the grey.
    (Color(0xFF5B615E), _white),
    (Color(0xFFA9AEAB), _ink),
    (Color(0xFFF6F7F5), _ink),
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
  static const solidAccent = Color(0xFFFF5330);
  static const solidFrame = Color(0xFFC3C8C4);
  static const solidBoard = Color(0xFF8B928E);
  static const solidJoint = Color(0xFF5B615E);
  static const solidIdle = Color(0xFFD3D6D2);
  static const solidInk = Color(0xFF141515);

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

/// The knob of the cardio level and the strip of the cardio time, the same in
/// both appearances.
// policy: allow-public-api a palette of the cardio pickers
abstract final class CardioPalette {
  /// The plate that the knob stands on, and a mark above the level.
  static const plate = Color(0xFFBCC2BE);
  static const mark = Color(0xFF5B615E);

  /// The black capsule of the minutes, from side to side with [stripStops].
  static const strip = [
    Color(0xFF050606),
    Color(0xFF202323),
    Color(0xFF3A3F3F),
    Color(0xFF202323),
    Color(0xFF050606),
  ];
  static const stripStops = [0.0, 0.28, 0.5, 0.72, 1.0];
  static const stripNumber = Color(0xFFFFFFFF);
}

/// The parts of the solid pickers that lie on the sheet itself.
@immutable
// policy: allow-public-api a palette of ZArt.
class PickerTones {
  const PickerTones({
    required this.solidDark,
    required this.solidCushion,
    required this.solidTick,
    required this.solidNumber,
    required this.solidOwn,
    required this.solidShade,
    required this.solidContact,
  });

  static const light = PickerTones(
    solidDark: Color(0xFF1B1D1D),
    solidCushion: Color(0xFF2B2F2F),
    solidTick: Color(0xFF9A9F9B),
    solidNumber: Color(0xFF5A5D5A),
    solidOwn: Color(0xFFB93414),
    solidShade: Color(0x33141515),
    solidContact: Color(0x59141515),
  );

  static const dark = PickerTones(
    solidDark: Color(0xFF3B4040),
    solidCushion: Color(0xFF3B4040),
    solidTick: Color(0xFF7C827E),
    solidNumber: Color(0xFFA6ABA6),
    solidOwn: Color(0xFFFF7A58),
    solidShade: Color(0x66000000),
    solidContact: Color(0x80000000),
  );

  /// Rubber: heads of dumbbells, collars and handles.
  final Color solidDark, solidCushion;

  /// The scale around a dumbbell, its numbers and an own weight on it.
  final Color solidTick, solidNumber, solidOwn;

  /// The shadow on the sheet, and the one of parts on each other.
  final Color solidShade, solidContact;
}
