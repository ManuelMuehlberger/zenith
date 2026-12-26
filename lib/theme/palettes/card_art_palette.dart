import 'package:material_ui/material_ui.dart';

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

/// The cards of Home with their pictures. In dark the shapes that are black on
/// a light ground are light.
@immutable
// policy: allow-public-api a palette of ZArt.
class CardTones {
  const CardTones(this.looks, {this.rim = 0});

  static const light = CardTones([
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
  ]);

  static const dark = CardTones([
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
      flat: Color(0xFF45190F),
      ink: Color(0xFFFFFFFF),
      art: [
        Color(0xFFFF5330),
        Color(0xFFFFD3C6),
        Color(0xFFFFFFFF),
        Color(0xFFB92F0E),
      ],
      far: Color(0xFFFF9F87),
      near: Color(0xFF7A1D06),
      done: Color(0xFFFF5330),
      now: Color(0xFFFFFFFF),
      sun: Color(0xFFFFD3C6),
      sea: [Color(0xFFCD4E30), Color(0xFF9F2E12), Color(0xFF6E1D09)],
    ),
    CardLook(
      flat: Color(0xFF3A403E),
      ink: Color(0xFFFFFFFF),
      art: [
        Color(0xFFFF5330),
        Color(0xFFF4F5F2),
        Color(0xFFFFD3C6),
        Color(0xFF8D918C),
      ],
      far: Color(0xFFB4B8B4),
      near: Color(0xFF1F2222),
      done: Color(0xFFFF5330),
      now: Color(0xFFFFFFFF),
      sun: Color(0xFFF4F5F2),
      sea: [Color(0xFF7C817E), Color(0xFF555A58), Color(0xFF242828)],
    ),
    CardLook(
      flat: Color(0xFF131414),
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
      sun: Color(0xFFF4F5F2),
      sea: [Color(0xFFB92F0E), Color(0xFF7A1D06), Color(0xFF4A1305)],
    ),
    CardLook(
      flat: Color(0xFF3C4140),
      ink: Color(0xFFFFFFFF),
      art: [
        Color(0xFFFF5330),
        Color(0xFFF4F5F2),
        Color(0xFFFFD3C6),
        Color(0xFFB92F0E),
      ],
      far: Color(0xFFFFD3C6),
      near: Color(0xFFFF5330),
      done: Color(0xFFF4F5F2),
      now: Color(0xFFFF5330),
      sun: Color(0xFFFF5330),
      sea: [Color(0xFFFF9982), Color(0xFFFF775A), Color(0xFFFF5330)],
    ),
  ], rim: 3);

  /// In the order of `CoverColor`.
  final List<CardLook> looks;

  /// How wide the colour of the card shows around a light button, which would
  /// melt into a white piece of the picture behind it.
  final double rim;
}

// policy: allow-public-api redesign contract
abstract final class CardArtPalette {
  /// What a strand is darkened with at its edge.
  static const shade = Color(0xFF141515);
  static const light = Color(0xFFFFFFFF);

  /// The soft edge of a hill or a wave on the one behind it.
  static const edge = Color(0x38141515);
}
