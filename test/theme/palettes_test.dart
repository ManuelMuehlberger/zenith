import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/theme/palettes.dart';
import 'package:zenith/theme/zenith_tokens.dart';

import '../helpers/contrast.dart';

void main() {
  const z = ZColors.light;

  test('the five mouths differ and the words on the mood card can be read', () {
    expect(MoodPalette.mouths.toSet(), hasLength(5));
    expect(contrastOf(z.ink, z.accent), greaterThanOrEqualTo(4.5));
    // Behind a chosen mood.
    expect(contrastOf(z.ink, MoodPalette.chosen), greaterThanOrEqualTo(4.5));
  });

  test('plate numbers can be read', () {
    // The pictures put white on the orange and the grey plate. The numbers are
    // large and bold, and the buttons say their weight to screen readers.
    for (final looks in [
      PlatePalette.zenith,
      PlatePalette.competition,
      PlatePalette.iron,
    ]) {
      expect(looks, hasLength(7));
      for (final (fill, number) in looks) {
        expect(
          contrastOf(number, fill),
          greaterThanOrEqualTo(3),
          reason: '$fill',
        );
      }
    }
  });

  test('the pictures on the cards stand out from their ground', () {
    for (final tones in [CardTones.light, CardTones.dark]) {
      expect(tones.looks, hasLength(5));
    }
    for (final (i, look) in CardTones.dark.looks.indexed) {
      for (final shape in [...look.art, look.done, look.now, look.far]) {
        // The deep orange is quiet on every ground, also in light.
        expect(contrastOf(shape, look.flat), greaterThan(1.6), reason: '$i');
      }
      // In dark what is still to come gets lighter, but on orange.
      expect(look.ink == CardArtPalette.light, i != 0, reason: '$i');
      expect(look.now, isNot(look.done), reason: '$i');
    }
    // Orange stays as it is.
    final (light, dark) = (CardTones.light.looks[0], CardTones.dark.looks[0]);
    expect(dark.art, light.art);
    expect(dark.sea, light.sea);
  });

  test('the cover tables hold every colour of covers.json', () {
    const order = ['orange', 'peach', 'steel', 'night', 'white'];
    final cases =
        jsonDecode(File('docs/design/data/covers.json').readAsStringSync())
            as List<dynamic>;
    String hex(Color c) =>
        '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}'
            .toUpperCase();
    for (final entry in cases.cast<Map<String, dynamic>>()) {
      final index = order.indexOf(entry['colour'] as String);
      final paths = (entry['paths'] as List).cast<Map<String, dynamic>>();
      if (paths.isEmpty) continue;
      expect(hex(CoverPalette.covers[index].first), entry['background']);
      if (entry['style'] == 'Horizon') continue;
      final known = {
        'NONE',
        ...CoverPalette.covers[index].map(hex),
        for (final (background, shape) in CoverPalette.tiles[index]) ...[
          hex(background),
          hex(shape),
        ],
      };
      for (final path in paths) {
        final fill = (path['fill'] as String).toUpperCase();
        expect(known, contains(fill), reason: '${entry['workout']} $fill');
      }
    }
  });

  test('a break can be made out on a dark card too', () {
    expect(
      contrastOf(ChartPalette.foldNight, ChartPalette.foldNightShade),
      greaterThan(1.7),
    );
  });

  test('gives each of five waves a colour of its own on their ground', () {
    expect(WavePalette.ranked.toSet(), hasLength(5));
    for (final waves in [ZArt.light.waves, ZArt.dark.waves]) {
      expect(WavePalette.ranked, isNot(contains(waves.ground)));
      expect(WavePalette.hill, hasLength(waves.hillPast.length));
    }
  });

  test('gold on peach is deeper, and its glow is soft', () {
    expect(CoverPalette.goldOnPeach, const Color(0xFFDDB26A));
    expect(ZShadows.goldGlow.single.color.a, lessThan(1));
    expect(ZShadows.goldCircle.single.offset, const Offset(0, 2));
  });

  test('the line of the mood can be made out on its card', () {
    expect(contrastOf(MoodPalette.line, z.accent), greaterThan(2.5));
    expect(MoodPalette.mouths, isNot(contains(MoodPalette.line)));
  });

  test('a loss looks neither like a gain nor like no value', () {
    for (final loss in WavePalette.loss) {
      expect(contrastOf(loss, FigureTones.onDark.none), greaterThan(2));
      // Steel has next to no colour, the gains have a lot.
      expect(HSVColor.fromColor(loss).saturation, lessThan(.15));
    }
    for (final gain in WavePalette.glow) {
      expect(HSVColor.fromColor(gain).saturation, greaterThan(.4));
    }
  });
}
