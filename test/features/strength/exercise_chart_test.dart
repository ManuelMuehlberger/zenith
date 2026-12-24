import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/features/strength/exercise_chart.dart';
import 'package:zenith/features/strength/exercise_chart_layout.dart';

import '../../helpers/redesign_checks.dart';
import 'strength_harness.dart';

final _points = [
  for (var i = 0; i < 4; i++)
    LiftPoint(
      date: today.subtract(Duration(days: 30 * (3 - i))),
      step: 40.0 + 5 * i,
      line: 50.0 + 5 * i,
      inFrame: i == 3,
    ),
];

Future<List<int?>> _pump(
  WidgetTester tester, {
  int? selected,
  double textScale = 1,
}) async {
  final picked = <int?>[];
  await pumpZ(
    tester,
    ExerciseChart(
      points: _points,
      today: today,
      shown: selected ?? 3,
      selected: selected,
      onSelected: picked.add,
      stepText: (value, {required long}) => '${value.round()}',
      describe: (index) => 'workout $index',
      semanticLabel: 'One-rep max and heaviest set',
    ),
    textScale: textScale,
  );
  return picked;
}

void main() {
  testWidgets('picks by tapping and dragging', (tester) async {
    final picked = await _pump(tester);
    final chart = tester.getRect(find.byType(ExerciseChart));

    await tester.tapAt(chart.centerLeft + const Offset(2, 0));
    await tester.dragFrom(
      chart.centerLeft + const Offset(2, 0),
      Offset(chart.width - 4, 0),
    );

    expect(picked.first, 0);
    expect(picked.last, 3);
  });

  testWidgets('reads its workouts to a screen reader', (tester) async {
    final semantics = tester.ensureSemantics();
    await _pump(tester, selected: 1);

    expect(
      tester.getSemantics(
        find.bySemanticsLabel('One-rep max and heaviest set'),
      ),
      isSemantics(
        value: 'workout 1',
        increasedValue: 'workout 2',
        decreasedValue: 'workout 0',
        hasIncreaseAction: true,
        hasDecreaseAction: true,
      ),
    );
    semantics.dispose();
  });

  testWidgets('grows with large text', (tester) async {
    await _pump(tester);
    final normal = tester.getSize(find.byType(ExerciseChart)).height;

    await _pump(tester, textScale: 2);

    expect(tester.takeException(), isNull);
    expect(
      tester.getSize(find.byType(ExerciseChart)).height,
      greaterThan(normal),
    );
    expect(find.byType(CustomPaint), findsWidgets);
  });

  testWidgets('keeps stairs and line for another picked day', (tester) async {
    LiftPainter painter() => tester
        .widgetList<CustomPaint>(find.byType(CustomPaint))
        .map((paint) => paint.painter)
        .whereType<LiftPainter>()
        .single;

    await _pump(tester);
    final first = painter();
    await _pump(tester);
    expect(painter().shouldRepaint(first), isFalse);
    expect(painter().layout, same(first.layout));

    await _pump(tester, selected: 1);
    expect(painter().shouldRepaint(first), isTrue);
    expect(painter().layout.sameGround(first.layout), isTrue);
    await _pump(tester, textScale: 2);
    expect(painter().layout.sameGround(first.layout), isFalse);
  });
}
