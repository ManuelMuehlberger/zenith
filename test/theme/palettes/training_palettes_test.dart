import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/cover.dart';
import 'package:zenith/theme/palettes.dart';
import 'package:zenith/theme/zenith_tokens.dart';

import '../../helpers/contrast.dart';

void main() {
  for (final (name, z, art) in const [
    ('light', ZColors.light, ZArt.light),
    ('dark', ZColors.dark, ZArt.dark),
  ]) {
    test('$name: each cover colour has its tint, the warm one is peach', () {
      final tints = art.running.coverTints;

      expect(tints, hasLength(CoverColor.values.length));
      for (final color in [
        CoverColor.orange,
        CoverColor.peach,
        CoverColor.white,
      ]) {
        expect(tints[color.index], z.peach);
      }
      expect(tints[CoverColor.steel.index], tints[CoverColor.night.index]);
    });

    test('$name: text on a tinted ground can be read (CO1)', () {
      for (final tint in art.running.coverTints) {
        // The full tint and the page are the two ends of every ground.
        for (final behind in [tint, z.page]) {
          expect(contrastOf(z.ink, behind), greaterThanOrEqualTo(4.5));
          expect(contrastOf(z.inkSoft, behind), greaterThanOrEqualTo(4.5));
        }
        // Large text.
        for (final behind in [tint, z.card]) {
          expect(
            contrastOf(art.running.restInk, behind),
            greaterThanOrEqualTo(3),
          );
        }
      }
    });

    test('$name: the open part of the progress line shows on each tint', () {
      for (final ground in [...art.running.coverTints, z.page]) {
        final line = Color.alphaBlend(art.running.laterSets, ground);
        expect(contrastOf(line, ground), greaterThanOrEqualTo(1.27));
      }
    });
  }

  test('the marks of the knob show on its plate', () {
    expect(
      contrastOf(CardioPalette.mark, CardioPalette.plate),
      greaterThanOrEqualTo(3),
    );
    expect(CardioPalette.strip, hasLength(CardioPalette.stripStops.length));
    expect(
      contrastOf(CardioPalette.stripNumber, CardioPalette.strip[2]),
      greaterThanOrEqualTo(4.5),
    );
  });
}
