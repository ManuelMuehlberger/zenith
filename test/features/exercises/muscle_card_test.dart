import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/muscle.dart';
import 'package:zenith/features/exercises/muscle_card.dart';
import 'package:zenith/theme/palettes.dart';
import 'package:zenith/ui/figure.dart';

import '../../helpers/dark.dart';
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

  testWidgets('the legend has the colours of the dark figure', (tester) async {
    await pumpZ(tester, inDark(_card));

    final dots = tester
        .widgetList<Container>(find.byType(Container))
        .map((box) => box.decoration)
        .whereType<BoxDecoration>()
        .map((d) => d.color);
    expect(
      dots,
      containsAllInOrder([FigurePalette.main, FigureTones.inDark.helper]),
    );
  });
}
