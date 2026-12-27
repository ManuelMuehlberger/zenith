import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/features/workouts/page_cards.dart';
import 'package:zenith/ui/dashes.dart';

import '../../helpers/redesign_checks.dart';
import 'workouts_harness.dart';

Widget _cards(List<String> actions) => SingleChildScrollView(
  child: Column(
    children: [
      BottomTiles(
        onEmpty: () => actions.add('empty'),
        onExercises: () => actions.add('exercises'),
      ),
    ],
  ),
);

void main() {
  testWidgets('every one of them acts', (tester) async {
    final actions = <String>[];
    await pumpZ(tester, _cards(actions));

    for (final label in ['Empty workout', 'Exercises']) {
      await tap(tester, label);
    }
    expect(actions, ['empty', 'exercises']);
    // Only the one that is not there yet is dashed.
    expect(
      find.byWidgetPredicate(
        (w) => w is CustomPaint && w.foregroundPainter is ZDashes,
      ),
      findsOneWidget,
    );
    // Side by side, as high as drawn.
    expect(tester.getSize(find.byType(BottomTiles)).height, 92);
    await expectAccessibleTargets(tester);
  });

  testWidgets('with large text the tiles go below each other', (tester) async {
    await pumpZ(tester, _cards([]), size: const Size(360, 780), textScale: 2);

    expect(tester.takeException(), isNull);
    expect(
      tester.getTopLeft(control('Exercises')).dy,
      greaterThan(tester.getBottomLeft(control('Empty workout')).dy),
    );
  });
}
