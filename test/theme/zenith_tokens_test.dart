import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/theme/zenith_tokens.dart';

import '../helpers/redesign_checks.dart';

void main() {
  test('steel runs at 160 degrees on wide and on square cards', () {
    const steel = ZColors.light;
    for (final size in const [Size(358, 90), Size(170, 170)]) {
      final bounds = Offset.zero & size;
      final turn = steel.steel.transform!.transform(bounds)!;
      final direction =
          MatrixUtils.transformPoint(turn, bounds.bottomCenter) -
          MatrixUtils.transformPoint(turn, bounds.topCenter);
      // CSS counts from the top, clockwise. 160 degrees points down and a
      // little to the right.
      expect(direction.direction * 180 / 3.14159265 + 90, closeTo(160, 0.01));
    }
  });

  testWidgets('Material adds no letter spacing to a text role', (tester) async {
    for (final role in const [
      ZText.clock,
      ZText.number,
      ZText.numberWord,
      ZText.total,
      ZText.title,
      ZText.heading,
      ZText.label,
      ZText.name,
      ZText.body,
      ZText.small,
      ZText.smallStrong,
      ZText.tiny,
    ]) {
      await pumpZ(tester, Material(child: Text('Text', style: role)));
      final shown = tester.widget<RichText>(find.byType(RichText)).text.style!;
      expect(shown.letterSpacing, role.letterSpacing);
      expect(role.letterSpacing, isNotNull);
    }
  });

  test('a moved list folds a little slower than a sheet opens', () {
    expect(ZMotion.fold, const Duration(milliseconds: 280));
  });

  test(
    'the waves change slower than a page and come back a little quicker',
    () {
      expect(ZMotion.waveTurn, const Duration(milliseconds: 360));
      expect(ZMotion.waveMorph, const Duration(milliseconds: 480));
      expect(ZMotion.waveReturn, const Duration(milliseconds: 320));
    },
  );

  test('a zoom starts and ends softly, and never turns back', () {
    expect(ZMotion.zoom, const Duration(milliseconds: 900));
    var before = 0.0;
    for (var i = 1; i <= 100; i++) {
      final now = ZMotion.glide.transform(i / 100);
      expect(now, greaterThanOrEqualTo(before));
      expect(now - before, lessThan(0.03));
      before = now;
    }
    expect(ZMotion.glide.transform(0.03), lessThan(0.01));
    expect(ZMotion.glide.transform(0.97), greaterThan(0.99));
  });

  test('the body glides slowly enough to be followed', () {
    expect(ZMotion.bodyGlide, const Duration(milliseconds: 800));
  });

  test('a cover rises calmly', () {
    expect(ZMotion.coverRises, const Duration(milliseconds: 900));
  });

  test('gold is the pair of CO7', () {
    const z = ZColors.light;
    expect(z.goldMark, const Color(0xFFF3D48E));
    expect(z.onGoldSoft, const Color(0xFF343737));
    expect(z.gold.colors, const [Color(0xFFFCEFD2), Color(0xFFEED7A3)]);
  });

  test('the rings open in about 0.6 s', () {
    expect(ZMotion.ringGrows, const Duration(milliseconds: 600));
    expect(ZMotion.ringStagger * 6, lessThan(ZMotion.ringGrows));
  });

  test('the rings have their own text', () {
    expect(ZText.ringName.fontSize, 14);
    expect(ZText.explain.fontSize, 16);
    expect(ZSize.pictureCorner, lessThan(ZSize.cardCorner));
  });
}
