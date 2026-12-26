import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/theme/palettes.dart';
import 'package:zenith/theme/zenith_tokens.dart';

double _contrast(Color foreground, Color background) {
  final a = Color.alphaBlend(foreground, background).computeLuminance();
  final b = background.computeLuminance();
  return a > b ? (a + 0.05) / (b + 0.05) : (b + 0.05) / (a + 0.05);
}

void main() {
  const z = ZColors.light;
  final white = z.card;

  test('the five mouths differ and the words on the mood card can be read', () {
    expect(MoodPalette.mouths.toSet(), hasLength(5));
    expect(_contrast(z.ink, z.accent), greaterThanOrEqualTo(4.5));
    // Behind a chosen mood.
    expect(_contrast(z.ink, MoodPalette.chosen), greaterThanOrEqualTo(4.5));
  });

  /// Every text colour with every background chapter 2 of the design puts it
  /// on.
  final text = <String, (Color, List<Color>)>{
    'ink': (
      z.ink,
      [z.page, z.card, z.peach, z.folder, ...z.steel.colors, z.accent],
    ),
    'inkSoft': (z.inkSoft, [z.page, z.card]),
    'onAccent': (z.onAccent, [z.accent]),
    'onPeachSoft': (z.onPeachSoft, [z.peach]),
    'onSteelSoft': (z.onSteelSoft, z.steel.colors),
    'onNight': (
      z.onNight,
      [...z.night.colors, z.training, z.trainingRaised, z.nightRaised],
    ),
    'onNightSoft': (z.onNightSoft, [...z.night.colors, z.training]),
    'onSelected': (z.onSelected, [z.selected]),
    'undo in the note': (white, [z.noteButton, z.ink]),
    'danger': (z.danger, [z.card, z.page]),
    'rest time': (z.accent, [z.training]),
  };

  for (final MapEntry(key: name, value: pair) in text.entries) {
    test('$name is readable on its backgrounds (CO1)', () {
      final (foreground, backgrounds) = pair;
      for (final background in backgrounds) {
        expect(
          _contrast(foreground, background),
          greaterThanOrEqualTo(4.5),
          reason: '$name on $background',
        );
      }
    });
  }

  test('marks and icons reach 3 to 1 (CO1)', () {
    expect(_contrast(z.switchOff, z.card), greaterThanOrEqualTo(3));
    expect(_contrast(z.dashed, z.card), greaterThanOrEqualTo(3));
    for (final night in z.night.colors) {
      expect(_contrast(z.accent, night), greaterThanOrEqualTo(3));
    }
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
          _contrast(number, fill),
          greaterThanOrEqualTo(3),
          reason: '$fill',
        );
      }
    }
  });

  test('cover cards are readable', () {
    for (final look in CoverPalette.looks) {
      for (final background in look.gradient?.colors ?? [look.background]) {
        expect(_contrast(look.ink, background), greaterThanOrEqualTo(4.5));
        expect(_contrast(look.sub, background), greaterThanOrEqualTo(4.5));
      }
    }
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

  test('white text is readable on the filling of a break', () {
    const white = Color(0xFFFFFFFF);
    expect(
      _contrast(white, RunningPalette.restFill),
      greaterThanOrEqualTo(4.5),
    );
  });

  test('a break can be made out on a dark card too', () {
    expect(
      _contrast(ChartPalette.foldNight, ChartPalette.foldNightShade),
      greaterThan(1.7),
    );
  });

  test('gives each of five waves a colour of its own on their ground', () {
    expect(WavePalette.ranked.toSet(), hasLength(5));
    expect(WavePalette.ranked, isNot(contains(WavePalette.ground)));
    expect(WavePalette.hill, hasLength(WavePalette.hillPast.length));
  });

  test('words on the card below a medal can be read', () {
    for (final ground in [
      MedalPalette.peachGround,
      MedalPalette.steelGround,
      MedalPalette.goldGround,
    ]) {
      for (final color in ground) {
        expect(
          _contrast(const Color(0xFF343737), color),
          greaterThanOrEqualTo(4.5),
        );
      }
    }
  });

  test('gold on peach is deeper, and its glow is soft', () {
    expect(CoverPalette.goldOnPeach, const Color(0xFFDDB26A));
    expect(ZShadows.goldGlow.single.color.a, lessThan(1));
    expect(ZShadows.goldCircle.single.offset, const Offset(0, 2));
  });

  test('the line of the mood can be made out on its card', () {
    expect(_contrast(MoodPalette.line, z.accent), greaterThan(2.5));
    expect(MoodPalette.mouths, isNot(contains(MoodPalette.line)));
  });

  test('a loss looks neither like a gain nor like no value', () {
    for (final loss in WavePalette.loss) {
      expect(_contrast(loss, FigurePalette.noneOnDark), greaterThan(2));
      // Steel has next to no colour, the gains have a lot.
      expect(HSVColor.fromColor(loss).saturation, lessThan(.15));
    }
    for (final gain in WavePalette.glow) {
      expect(HSVColor.fromColor(gain).saturation, greaterThan(.4));
    }
  });
}
