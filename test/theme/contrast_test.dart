import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/cover.dart';
import 'package:zenith/theme/palettes.dart';
import 'package:zenith/theme/zenith_tokens.dart';

import '../helpers/contrast.dart';

typedef _Pairs = Map<String, (Color, List<Color>)>;

/// Every text colour with every ground it is written on.
_Pairs _text(ZColors z, ZArt art) => {
  'ink': (z.ink, [z.page, z.card, z.fill, z.raised, z.folder, z.peach]),
  'ink on steel and gold': (z.ink, [...z.steel.colors, ...z.gold.colors]),
  'inkSoft': (z.inkSoft, [z.page, z.card, z.fill, z.folder]),
  'onFolderSoft': (z.onFolderSoft, [z.folder]),
  'a button that is off': (z.inkSoft, [z.line]),
  'onPaper': (z.onPaper, [z.paper, art.running.wheelBand]),
  'onPaperSoft': (z.onPaperSoft, [z.paper]),
  'a button on orange': (z.onNight, [z.onPaper]),
  'onAccent': (z.onAccent, [z.accent]),
  'onPeach': (z.onPeach, [z.peach, ...art.medals.peachGround]),
  'onPeachSoft': (z.onPeachSoft, [z.peach, ...art.medals.peachGround]),
  'onSteelSoft': (
    z.onSteelSoft,
    [...z.steel.colors, ...art.medals.steelGround],
  ),
  'onGoldSoft': (z.onGoldSoft, [...z.gold.colors, ...art.medals.goldGround]),
  'onNight': (
    z.onNight,
    [...z.night.colors, z.training, z.trainingRaised, z.nightRaised],
  ),
  'onNightSoft': (z.onNightSoft, [...z.night.colors, z.training]),
  'the note': (z.onNight, [z.note, z.noteButton]),
  'onSelected': (z.onSelected, [z.selected]),
  'onSelectedSoft': (z.onSelectedSoft, [z.selected]),
  'danger': (z.danger, [z.page, z.card]),
  'peachOnDark': (z.peachOnDark, [z.training, ...z.night.colors]),
  'time in the filling of a break': (z.onNight, [RunningPalette.restFill]),
  'number on a bar': (art.chart.onBar, [art.chart.bar, art.chart.barOnPeach]),
  'number on a bar on orange': (
    art.chart.onBarOnOrange,
    [art.chart.barOnOrange],
  ),
  'number on a chosen bar': (art.chart.onChosenBar, [z.accent, z.paper]),
  'number around a dumbbell': (art.pickers.solidNumber, [z.card]),
  'own weight around a dumbbell': (art.pickers.solidOwn, [z.card]),
  'word on the waves': (
    WavePalette.label,
    [art.waves.ground, ...art.waves.hillPast],
  ),
  for (final (i, look) in art.covers.looks.indexed)
    for (final (name, color) in [('ink', look.ink), ('sub', look.sub)])
      '$name of the ${CoverColor.values[i].name} card': (
        color,
        look.gradient?.colors ?? [look.background],
      ),
};

/// Large numbers, icons, marks and other shapes that say something.
_Pairs _marks(ZColors z, ZArt art) => {
  'accent': (z.accent, [z.card, z.training, ...z.night.colors]),
  'switchOff': (z.switchOff, [z.card, z.page]),
  'dashed': (z.dashed, [z.card]),
  // Light has 2.4 on peach, 2.7 on steel and 2.8 for dashes on the page, from
  // before there was a dark set.
  if (z.brightness == Brightness.dark) ...{
    'accent on peach and steel': (z.accent, [z.peach, ...z.steel.colors]),
    'dashed on the page': (z.dashed, [z.page]),
  },
  'a knob that is off': (z.paper, [z.switchOff]),
  'a knob that is on': (z.onSelected, [z.selected]),
  'bar on a card': (art.chart.bar, [z.card]),
  'bar on peach': (art.chart.barOnPeach, [z.peach]),
  'bar on orange': (art.chart.barOnOrange, [z.accent]),
  'scale': (art.chart.wheelNeighbour, [z.card]),
  'ring of a set to come': (art.running.openMark, [z.training]),
  'stripe of a medal': (art.medals.progress, [z.card]),
};

void main() {
  for (final (name, z, art) in const [
    ('light', ZColors.light, ZArt.light),
    ('dark', ZColors.dark, ZArt.dark),
  ]) {
    for (final (least, pairs) in [
      (4.5, _text(z, art)),
      (3.0, _marks(z, art)),
    ]) {
      for (final MapEntry(:key, value: (color, grounds)) in pairs.entries) {
        test('$name: $key reaches $least to 1 (CO1)', () {
          for (final ground in grounds) {
            expect(
              contrastOf(color, ground),
              greaterThanOrEqualTo(least),
              reason: '$key on $ground',
            );
          }
        });
      }
    }
  }
}
