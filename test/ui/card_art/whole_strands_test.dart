import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/cover.dart';
import 'package:zenith/ui/card_art/whole_strands.dart';
import 'package:zenith/ui/cover_paths.dart';

import 'card_harness.dart';

void main() {
  List<CoverExercise> rows(List<int> sets, [CoverFamily? family]) =>
      coverRows(cover(CoverStyle.thread, sets: sets, family: family)).rows;

  /// How often the ground shows again between strands.
  int cuts(List<Invocation> paths) => paths
      .where(
        (call) =>
            (call.positionalArguments[1] as Paint).blendMode == BlendMode.clear,
      )
      .length;

  test('the thread has a loop for each set', () {
    int loops(List<int> sets) =>
        cuts(callsOf((card) => paintThread(card, rows(sets)), #drawPath));
    expect(loops(const [1]), 1);
    expect(loops(const [4, 3, 3]), 10);
    expect(loops(const [10, 10, 10]), 30);
  });

  test('cardio alone is one wave without a loop', () {
    final wave = callsOf(
      (card) => paintThread(card, rows(const [1], CoverFamily.cardio)),
      #drawPath,
    );
    // The edge, the colour and the light of one strand.
    expect(wave, hasLength(3));
  });

  test('the braid stays above the buttons', () {
    for (final sets in const [
      [1],
      [5, 5],
      [4, 3, 3, 3],
      [5, 5, 5, 5, 5, 5, 5, 5, 5, 5],
    ]) {
      for (final call in callsOf(
        (card) => paintBraid(card, rows(sets)),
        #drawPath,
      )) {
        final path = call.positionalArguments[0] as Path;
        expect(path.getBounds().bottom, lessThan(cardSize.height - 60));
        expect(path.getBounds().top, greaterThan(0));
      }
    }
  });
}
