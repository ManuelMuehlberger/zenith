import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/theme/zenith_tokens.dart';

String _hex(Color color) =>
    color.toARGB32().toRadixString(16).padLeft(8, '0').toUpperCase();

void main() {
  test('light has the colours it had before there was a dark set', () {
    const z = ZColors.light;
    final values = {
      z.page: 'FFEFF0ED',
      z.card: 'FFFFFFFF',
      z.ink: 'FF141515',
      z.inkSoft: 'FF5A5D5A',
      z.line: 'FFD5D7D2',
      z.accent: 'FFFF5330',
      z.onAccent: 'FF141515',
      z.peach: 'FFFFD3C6',
      z.onPeachSoft: 'FF434646',
      z.onSteelSoft: 'FF343737',
      z.onGoldSoft: 'FF343737',
      z.goldMark: 'FFF3D48E',
      z.onNight: 'FFFFFFFF',
      z.onNightSoft: 'FFADB1AD',
      z.training: 'FF141515',
      z.trainingRaised: 'FF2C2E2E',
      z.nightRaised: 'FF3A3D3D',
      z.noteButton: 'FF434646',
      z.folder: 'FFD9DBD7',
      z.switchOff: 'FF7A7E7B',
      z.grabber: 'FFC4C7C2',
      z.dashed: 'FF8D918C',
      z.danger: 'FFB3260A',
      z.backdrop: '80000000',
      z.selected: 'FF141515',
      z.onSelected: 'FFFFFFFF',
    };
    values.forEach((color, hex) => expect(_hex(color), hex));
    expect(z.steel.colors.map(_hex), ['FFE9EBE8', 'FFB9BEBA']);
    expect(z.gold.colors.map(_hex), ['FFFCEFD2', 'FFEED7A3']);
    expect(z.night.colors.map(_hex), ['FF262929', 'FF131414']);
  });

  test('in light the newer roles are the ones their places had', () {
    const z = ZColors.light;
    expect(z.fill, z.page);
    expect([z.paper, z.usualSwatch], everyElement(z.card));
    expect([z.onPaper, z.onPeach, z.note, z.shadow], everyElement(z.ink));
    expect(z.onPaperSoft, z.inkSoft);
    expect(z.onFolderSoft, z.onPeachSoft);
    expect(z.peachOnDark, z.peach);
    expect(z.onSelectedSoft, z.onNightSoft);
    expect(z.steelButton, z.card.withValues(alpha: 0.6));
  });

  test('dark has the same orange, and paper and its text stay', () {
    const light = ZColors.light;
    const dark = ZColors.dark;
    expect(dark.accent, light.accent);
    expect(dark.onAccent, light.onAccent);
    expect(dark.goldMark, light.goldMark);
    expect(dark.onPaper, light.onPaper);
    expect(dark.onPaperSoft, light.onPaperSoft);
    expect(dark.paper.computeLuminance(), greaterThan(0.85));
    expect(dark.shadow, const Color(0xFF000000));
    expect(
      [light.brightness, dark.brightness],
      [Brightness.light, Brightness.dark],
    );
  });

  test('on dark a card lies above the page and a fill above the card', () {
    const z = ZColors.dark;
    final steps = [
      for (final color in [z.page, z.card, z.training, z.fill])
        color.computeLuminance(),
    ];
    expect(steps, [...steps]..sort());
  });

  test('the sets never mix', () {
    expect(ZColors.light.lerp(ZColors.dark, 0.4), ZColors.light);
    expect(ZColors.light.lerp(ZColors.dark, 0.6), ZColors.dark);
    expect(ZColors.light.lerp(null, 1), ZColors.light);
  });
}
