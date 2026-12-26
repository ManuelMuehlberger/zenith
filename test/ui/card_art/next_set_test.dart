import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/cover.dart';
import 'package:zenith/theme/palettes.dart';
import 'package:zenith/ui/card_art/next_set.dart';

import 'card_harness.dart';

void main() {
  test('it is the same with the same sets', () {
    const next = NextSet(family: CoverFamily.back, done: 1, sets: 3);
    // Not constant, or it would be the same object.
    // ignore: prefer_const_constructors
    final same = NextSet(family: CoverFamily.back, done: 1, sets: 3);
    expect(same, next);
    expect(same.hashCode, next.hashCode);
    expect(
      const NextSet(family: CoverFamily.back, done: 2, sets: 3),
      isNot(next),
    );
  });

  for (final style in CoverStyle.values) {
    test('${style.name} shows the next set in the colour for it', () {
      for (final color in CoverColor.values) {
        for (final (done, sets) in const [(0, 1), (0, 3), (2, 3), (6, 10)]) {
          final next = NextSet(
            family: CoverFamily.legs,
            done: done,
            sets: sets,
          );
          final colors = {
            ...colorsOf(
              (card) => paintNextSet(card, style, next),
              color: color,
            ),
          };
          final look = CardTones.light.looks[color.index];
          // Hills are orange, as the sun above already has the other colour.
          final now = style == CoverStyle.horizon && look.art.first != look.ink
              ? look.art.first
              : look.now;
          expect(
            colors,
            contains(now.toARGB32()),
            reason: '$color $done of $sets',
          );
        }
      }
    });

    testWidgets('${style.name} looks different after a set', (tester) async {
      Future<List<int>> after(int done) => pixelsOf(
        tester,
        (card) => paintNextSet(
          card,
          style,
          NextSet(family: CoverFamily.chest, done: done, sets: 3),
        ),
      );
      expect(await after(1), isNot(await after(2)));
    });
  }
}
