import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Colours by role, one set for each appearance. Widgets never name a colour
/// value and never ask which set is in use.
@immutable
// policy: allow-public-api redesign contract
class ZColors extends ThemeExtension<ZColors> {
  const ZColors({
    required this.brightness,
    required this.page,
    required this.fill,
    required this.raised,
    required this.card,
    required this.paper,
    required this.onPaper,
    required this.onPaperSoft,
    required this.ink,
    required this.inkSoft,
    required this.line,
    required this.accent,
    required this.onAccent,
    required this.peach,
    required this.onPeach,
    required this.onPeachSoft,
    required this.peachOnDark,
    required this.usualSwatch,
    required this.steel,
    required this.onSteelSoft,
    required this.steelArrow,
    required this.steelButton,
    required this.secondOnColour,
    required this.gold,
    required this.goldFrame,
    required this.onGoldSoft,
    required this.goldMark,
    required this.night,
    required this.onNight,
    required this.onNightSoft,
    required this.training,
    required this.trainingRaised,
    required this.nightRaised,
    required this.note,
    required this.noteButton,
    required this.folder,
    required this.onFolderSoft,
    required this.switchOff,
    required this.grabber,
    required this.dashed,
    required this.danger,
    required this.backdrop,
    required this.shadow,
    required this.selected,
    required this.onSelected,
    required this.onSelectedSoft,
  });

  static const light = ZColors(
    brightness: Brightness.light,
    page: Color(0xFFEFF0ED),
    fill: Color(0xFFEFF0ED),
    raised: Color(0xFFFFFFFF),
    card: Color(0xFFFFFFFF),
    paper: Color(0xFFFFFFFF),
    onPaper: Color(0xFF141515),
    onPaperSoft: Color(0xFF5A5D5A),
    ink: Color(0xFF141515),
    inkSoft: Color(0xFF5A5D5A),
    line: Color(0xFFD5D7D2),
    accent: Color(0xFFFF5330),
    onAccent: Color(0xFF141515),
    peach: Color(0xFFFFD3C6),
    onPeach: Color(0xFF141515),
    onPeachSoft: Color(0xFF434646),
    peachOnDark: Color(0xFFFFD3C6),
    usualSwatch: Color(0xFFFFFFFF),
    steel: LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [Color(0xFFE9EBE8), Color(0xFFB9BEBA)],
      transform: _SteelAngle(),
    ),
    onSteelSoft: Color(0xFF343737),
    steelArrow: Color(0xFF434646),
    steelButton: Color(0x99FFFFFF),
    secondOnColour: Color.from(alpha: .92, red: 1, green: 1, blue: 1),
    gold: LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [Color(0xFFFCEFD2), Color(0xFFEED7A3)],
      transform: _SteelAngle(),
    ),
    goldFrame: LinearGradient(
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
    note: Color(0xFF141515),
    noteButton: Color(0xFF434646),
    folder: Color(0xFFD9DBD7),
    onFolderSoft: Color(0xFF434646),
    switchOff: Color(0xFF7A7E7B),
    grabber: Color(0xFFC4C7C2),
    dashed: Color(0xFF8D918C),
    danger: Color(0xFFB3260A),
    backdrop: Color(0x80000000),
    shadow: Color(0xFF141515),
    selected: Color(0xFF141515),
    onSelected: Color(0xFFFFFFFF),
    onSelectedSoft: Color(0xFFADB1AD),
  );

  static const dark = ZColors(
    brightness: Brightness.dark,
    page: Color(0xFF0E0F0F),
    fill: Color(0xFF2C2F2F),
    raised: Color(0xFF414545),
    card: Color(0xFF1C1E1E),
    paper: Color(0xFFF4F5F2),
    onPaper: Color(0xFF141515),
    onPaperSoft: Color(0xFF5A5D5A),
    ink: Color(0xFFF4F5F2),
    inkSoft: Color(0xFFA6ABA6),
    line: Color(0xFF323535),
    accent: Color(0xFFFF5330),
    onAccent: Color(0xFF141515),
    peach: Color(0xFF45190F),
    onPeach: Color(0xFFFFD3C6),
    onPeachSoft: Color(0xFFDDB0A2),
    peachOnDark: Color(0xFFFFD3C6),
    usualSwatch: Color(0x33FFD3C6),
    steel: LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [Color(0xFF3E4442), Color(0xFF272B2A)],
      transform: _SteelAngle(),
    ),
    onSteelSoft: Color(0xFFD0D4D0),
    steelArrow: Color(0xFFD0D4D0),
    steelButton: Color(0x1FFFFFFF),
    secondOnColour: Color(0xFF2C2F2F),
    gold: LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [Color(0xFF5A4622), Color(0xFF3A2D15)],
      transform: _SteelAngle(),
    ),
    goldFrame: LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [Color(0xFFFCEFD2), Color(0xFFEED7A3)],
      transform: _SteelAngle(),
    ),
    onGoldSoft: Color(0xFFE6DBC2),
    goldMark: Color(0xFFF3D48E),
    night: LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [Color(0xFF2E3333), Color(0xFF1A1C1C)],
      stops: [0, 0.7],
    ),
    onNight: Color(0xFFFFFFFF),
    onNightSoft: Color(0xFFB4B8B4),
    training: Color(0xFF2A2D2D),
    trainingRaised: Color(0xFF414545),
    nightRaised: Color(0xFF3E4343),
    note: Color(0xFF363A3A),
    noteButton: Color(0xFF565B5B),
    folder: Color(0xFF282B2B),
    onFolderSoft: Color(0xFFA6ABA6),
    switchOff: Color(0xFF656A68),
    grabber: Color(0xFF4C5050),
    dashed: Color(0xFF747A76),
    danger: Color(0xFFFF8F7A),
    backdrop: Color(0xA6000000),
    shadow: Color(0xFF000000),
    selected: Color(0xFFF4F5F2),
    onSelected: Color(0xFF141515),
    onSelectedSoft: Color(0xFF5A5D5A),
  );

  /// Which set this is, for what the system draws. Not for picking a colour.
  final Brightness brightness;

  /// The background of a page, and nothing else.
  final Color page;

  /// Quiet areas inside cards and sheets: icon squares, fields, second buttons,
  /// steppers, chips, choices that are not selected.
  final Color fill;

  /// A button that lies on [fill].
  final Color raised;

  /// Stays white in both sets, for what is entered or chosen, with its text.
  final Color paper, onPaper, onPaperSoft;

  final Color card, ink, inkSoft, line, accent, onAccent, danger, backdrop;

  /// The first and the second text on [peach].
  final Color peach, onPeach, onPeachSoft;

  /// Peach as a text colour on dark cards.
  final Color peachOnDark;

  /// The usual amount in a legend on [peach].
  final Color usualSwatch;

  /// The round buttons on [steel].
  final Color steelButton;

  /// The second button on a coloured card that is not orange.
  final Color secondOnColour;

  /// The arrow of a card on [steel] that opens a page.
  final Color steelArrow;
  final Color onSteelSoft, onNight, onNightSoft, onGoldSoft, goldMark;
  final Color training, trainingRaised, nightRaised, folder;
  final Color switchOff, grabber, dashed;

  /// The second text on [folder].
  final Color onFolderSoft;

  /// The ground of the short note at the bottom, and its button.
  final Color note, noteButton;

  /// Every shadow. [ink] would glow in the dark set.
  final Color shadow;
  final Color selected, onSelected, onSelectedSoft;
  final LinearGradient steel, night, gold;

  /// Gold that shines in both sets, on a frame, a small circle or a pill. [gold]
  /// is the ground of a card.
  final LinearGradient goldFrame;

  @override
  ZColors copyWith() => this;

  /// The sets never mix: a change of appearance switches at once.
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
