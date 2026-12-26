import 'package:material_ui/material_ui.dart';

/// The muscle figure.
// policy: allow-public-api redesign contract
abstract final class FigurePalette {
  /// Tones of the amounts, by share of the largest group.
  // Moves to ZArt.
  static const none = Color(0xFFCDD0CB);
  // Moves to ZArt.
  static const light = Color(0xFFF7B5A2);
  // Moves to ZArt.
  static const medium = Color(0xFFFF6A48);
  // Moves to ZArt.
  static const strong = Color(0xFFC4320F);

  /// Roles of a muscle in an exercise.
  static const main = Color(0xFFFF5330);
  // Moves to ZArt.
  static const helper = Color(0xFFF7B5A2);

  static const noneOnDark = Color(0xFF4A4D4D);

  /// The parts that are never coloured.
  // Moves to ZArt.
  static const body = Color(0xFFE3E5E1);
  // Moves to ZArt.
  static const detail = Color(0xFFD3D6D1);
  // Moves to ZArt.
  static const hair = Color(0xFFA9ADA8);
  // Moves to ZArt.
  static const ponytail = Color(0xFF979C96);
  static const bodyOnDark = Color(0xFF353838);
  static const detailOnDark = Color(0xFF414545);
  static const hairOnDark = Color(0xFF5E6262);
  static const ponytailOnDark = Color(0xFF6F7474);

  /// Around a main muscle on a dark card.
  static const glowOnDark = Color(0x8CFF5330);
}

/// The muscle figure on a page or card. On dark, more work is brighter.
@immutable
// policy: allow-public-api a palette of ZArt.
class FigureTones {
  const FigureTones({
    required this.none,
    required this.light,
    required this.medium,
    required this.strong,
    required this.helper,
    required this.body,
    required this.detail,
    required this.hair,
    required this.ponytail,
  });

  static const inLight = FigureTones(
    none: FigurePalette.none,
    light: FigurePalette.light,
    medium: FigurePalette.medium,
    strong: FigurePalette.strong,
    helper: FigurePalette.helper,
    body: FigurePalette.body,
    detail: FigurePalette.detail,
    hair: FigurePalette.hair,
    ponytail: FigurePalette.ponytail,
  );

  static const inDark = FigureTones(
    none: Color(0xFF3E4343),
    light: Color(0xFF8A3E2C),
    medium: Color(0xFFCC4A27),
    strong: Color(0xFFFF7A58),
    helper: Color(0xFF9A4630),
    body: Color(0xFF313535),
    detail: Color(0xFF3A3E3E),
    hair: Color(0xFF5E6262),
    ponytail: Color(0xFF6F7474),
  );

  /// The figure on the surfaces that are dark in both sets.
  static const onDark = FigureTones(
    none: FigurePalette.noneOnDark,
    light: Color(0xFFF7B5A2),
    medium: Color(0xFFFF6A48),
    strong: Color(0xFFC4320F),
    helper: Color(0xFFF7B5A2),
    body: FigurePalette.bodyOnDark,
    detail: FigurePalette.detailOnDark,
    hair: FigurePalette.hairOnDark,
    ponytail: FigurePalette.ponytailOnDark,
  );

  /// Tones of the amounts, by share of the largest group.
  final Color none, light, medium, strong;

  /// The role of a muscle that helps. The main one is [FigurePalette.main].
  final Color helper;

  /// The parts that are never coloured.
  final Color body, detail, hair, ponytail;
}
