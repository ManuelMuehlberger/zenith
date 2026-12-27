import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/cover.dart';
import 'package:zenith/theme/palettes.dart';
import 'package:zenith/theme/zenith_theme.dart';
import 'package:zenith/theme/zenith_tokens.dart';

List<List<BoxShadow>> _shadows(ZArt art) => [
  art.shadows.header,
  art.shadows.note,
  art.shadows.largeCover,
  art.shadows.stackedCard,
  art.shadows.folderPocket,
  art.shadows.medal,
  art.shadows.openCard,
  art.shadows.liftedRow,
  art.shadows.coverButton,
  art.shadows.smallCover,
  art.shadows.startCover,
];

void main() {
  testWidgets('a drawing gets the set of the theme around it', (tester) async {
    for (final (brightness, art) in const [
      (Brightness.light, ZArt.light),
      (Brightness.dark, ZArt.dark),
    ]) {
      await tester.pumpWidget(
        Theme(data: zenithTheme(brightness), child: const SizedBox()),
      );
      expect(tester.element(find.byType(SizedBox)).art, same(art));
    }
  });

  test('a painter can tell the sets apart, and a switch does not mix them', () {
    expect(ZArt.light.chart, isNot(ZArt.dark.chart));
    expect(ZArt.light.lerp(ZArt.dark, 0.4), ZArt.light);
    expect(ZArt.light.lerp(ZArt.dark, 0.6), ZArt.dark);
  });

  test('on dark more work is brighter, on light it is darker', () {
    List<double> steps(FigureTones figure) => [
      for (final tone in [figure.light, figure.medium, figure.strong])
        tone.computeLuminance(),
    ];
    final dark = steps(ZArt.dark.figure);
    final light = steps(ZArt.light.figure);
    expect(dark, [...dark]..sort());
    expect(light.reversed, [...light]..sort());
    final heat = [
      for (final color in ZArt.dark.figure.heat) color.computeLuminance(),
    ];
    expect(heat, [...heat]..sort());
  });

  test('a figure on a dark card looks the same in both sets', () {
    const onDark = FigureTones.onDark;
    const light = FigureTones.inLight;
    expect(
      [onDark.light, onDark.medium, onDark.strong, onDark.helper],
      [light.light, light.medium, light.strong, light.helper],
    );
    expect(onDark.none, FigurePalette.noneOnDark);
  });

  test('only dark puts a hairline around every cover', () {
    expect(ZArt.light.covers.alwaysRing, isFalse);
    expect(ZArt.dark.covers.alwaysRing, isTrue);
    for (final art in [ZArt.light, ZArt.dark]) {
      expect(art.covers.looks, hasLength(CoverColor.values.length));
    }
  });

  test('light has the edges and the wheel it had before', () {
    const z = ZColors.light;
    const art = ZArt.light;
    expect(art.running.wheelBand, z.page);
    expect(art.shadows.cardEdge, z.card.withValues(alpha: 0.28));
    expect(art.shadows.folderEdge, z.card.withValues(alpha: 0.7));
    final steel = art.covers.looks[CoverColor.steel.index];
    expect(steel.gradientLike(z.steel), z.steel);
  });

  test('the rings have a ground for each appearance', () {
    expect(ZArt.light.rings.ground, isNot(ZArt.dark.rings.ground));
    expect(RingPalette.tones, hasLength(7));
  });

  test('shadows keep their place and turn black on dark', () {
    final light = _shadows(ZArt.light);
    final dark = _shadows(ZArt.dark);
    for (var i = 0; i < light.length; i++) {
      final (a, b) = (light[i].single, dark[i].single);
      expect((a.offset, a.blurRadius), (b.offset, b.blurRadius));
      expect(a.color.withValues(alpha: 1), ZColors.light.shadow);
      expect(b.color.withValues(alpha: 1), ZColors.dark.shadow);
      expect(b.color.a, greaterThan(a.color.a));
    }
  });
}
