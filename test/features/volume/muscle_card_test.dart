import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/insights.dart';
import 'package:zenith/domain/muscle.dart';
import 'package:zenith/features/volume/muscle_card.dart';
import 'package:zenith/features/volume/muscle_row.dart';
import 'package:zenith/features/volume/volume_controller.dart';
import 'package:zenith/ui/figure.dart';

import '../../helpers/redesign_checks.dart';
import 'volume_harness.dart';

Future<void> _pump(
  WidgetTester tester, {
  Size size = const Size(390, 900),
  double textScale = 1,
}) => pumpZ(
  tester,
  SingleChildScrollView(
    child: MuscleCard(
      sets: sampleStores().insights.volume(Timeframe.days7),
      shape: FigureShape.male,
      controller: VolumeController(),
    ),
  ),
  size: size,
  textScale: textScale,
);

void main() {
  testWidgets('lists all muscles beside a figure that says the same', (
    tester,
  ) async {
    await _pump(tester);

    expect(find.byType(MuscleRow), findsNWidgets(10));
    final figure = tester.widget<BodyFigure>(find.byType(BodyFigure));
    expect(figure.shape, FigureShape.male);
    expect(figure.semanticLabel, startsWith('Chest 7 sets, Back 11 sets, '));
    expect(figure.tones[Muscle.shoulders], MuscleTone.strong);
    expect(tester.getSize(find.byType(BodyFigure)).width, 171);
    expect(find.text('your usual'), findsOneWidget);
    // All rows share the scale of the largest amount.
    expect(
      tester.widgetList<MuscleRow>(find.byType(MuscleRow)).map((r) => r.max),
      everyElement(12.5),
    );
  });

  testWidgets('puts the figure above the rows with large text', (tester) async {
    await _pump(tester, size: const Size(360, 780), textScale: 2);

    expect(tester.takeException(), isNull);
    expect(
      tester.getBottomLeft(find.byType(BodyFigure)).dy,
      lessThan(tester.getTopLeft(find.text('Chest')).dy),
    );
  });

  testWidgets('makes the figure smaller on a narrow phone', (tester) async {
    await _pump(tester, size: const Size(320, 900));

    expect(tester.takeException(), isNull);
    expect(tester.getSize(find.byType(BodyFigure)).width, lessThan(171));
  });
}
