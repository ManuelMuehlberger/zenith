import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/muscle.dart';
import 'package:zenith/features/exercises/muscle_card.dart';
import 'package:zenith/ui/figure.dart';

import '../../helpers/redesign_checks.dart';

const _card = MuscleCard(
  main: Muscle.chest,
  helpers: [Muscle.triceps, Muscle.shoulders],
  shape: FigureShape.male,
);

void main() {
  testWidgets('both figures are read once, with their content', (tester) async {
    await pumpZ(tester, _card);

    expect(find.byType(BodyFigure), findsNWidgets(2));
    expect(
      find.bySemanticsLabel(
        'Chest: Main. Shoulders, Triceps: Helps, counts half',
      ),
      findsOneWidget,
    );
  });

  testWidgets('without helpers only the main muscle is named', (tester) async {
    await pumpZ(
      tester,
      const MuscleCard(
        main: Muscle.calves,
        helpers: [],
        shape: FigureShape.female,
      ),
    );

    expect(find.text('Helps, counts half'), findsNothing);
    expect(find.bySemanticsLabel('Calves: Main'), findsOneWidget);
  });

  testWidgets('large text puts the figures below', (tester) async {
    await expectFitsLargeText(
      tester,
      const SingleChildScrollView(child: _card),
    );

    expect(
      tester.getTopLeft(find.byType(BodyFigure).first).dy,
      greaterThan(tester.getBottomLeft(find.text('Helps, counts half')).dy),
    );
  });
}
