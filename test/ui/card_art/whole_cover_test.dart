import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/cover.dart';
import 'package:zenith/theme/palettes.dart';
import 'package:zenith/ui/card_art/whole_cover.dart';

import 'card_harness.dart';

void main() {
  for (final style in CoverStyle.values) {
    testWidgets('${style.name} is drawn for any workout and moves', (
      tester,
    ) async {
      for (final sets in const [
        <int>[],
        [1],
        [5],
        [4, 3],
        [4, 3, 3, 3],
        [5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5],
      ]) {
        final pixels = await pixelsOf(
          tester,
          (card) => paintWholeCover(card, cover(style, sets: sets)),
        );
        expect(pixels.any((value) => value != 0), isTrue, reason: '$sets');
      }

      Future<List<int>> at(double swipe) => pixelsOf(
        tester,
        (card) => paintWholeCover(card, cover(style)),
        swipe: swipe,
      );
      // The thread is the same wherever its card is.
      expect(
        await at(0.5),
        style == CoverStyle.thread ? await at(0) : isNot(await at(0)),
      );
    });
  }

  test('a workout without sets is faint', () {
    final ghost = callsOf(
      (card) => paintWholeCover(card, cover(CoverStyle.rings, sets: const [])),
      #saveLayer,
    ).single;
    expect(
      (ghost.positionalArguments[1] as Paint).color.a,
      closeTo(CoverPalette.ghostOpacity, 0.01),
    );
  });

  test('the mosaic has a tile for each set', () {
    final tiles = callsOf(
      (card) => paintWholeCover(card, cover(CoverStyle.mosaic)),
      #drawRect,
    );
    expect(tiles, hasLength(10));
  });

  test('one or two exercises still make a flower', () {
    int petals(List<int> sets) => callsOf(
      (card) => paintWholeCover(card, cover(CoverStyle.bloom, sets: sets)),
      #rotate,
    ).length;
    // Each petal has a smaller one inside.
    expect(petals(const [3]), 12);
    expect(petals(const [3, 3]), 12);
    expect(petals(const [3, 3, 3]), 6);
  });

  test('nothing is blurred, that is too slow while swiping', () {
    for (final style in CoverStyle.values) {
      final paths = callsOf(
        (card) => paintWholeCover(card, cover(style)),
        #drawPath,
      );
      for (final call in paths) {
        expect((call.positionalArguments[1] as Paint).maskFilter, isNull);
      }
    }
  });

  test('cardio alone has soft hills', () {
    final hills = callsOf(
      (card) => paintWholeCover(
        card,
        cover(CoverStyle.horizon, sets: const [1], family: CoverFamily.cardio),
      ),
      #drawPath,
    );
    final filled = hills.where(
      (call) =>
          (call.positionalArguments[1] as Paint).style == PaintingStyle.fill,
    );
    // The sun, then four hills.
    expect(filled, hasLength(5));
  });
}
