import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/insights.dart';
import 'package:zenith/features/strength/strength_controller.dart';
import 'package:zenith/features/strength/strength_curve.dart';
import 'package:zenith/ui/charts.dart';
import 'package:zenith/ui/controls.dart';

import '../../helpers/redesign_checks.dart';
import 'strength_harness.dart';

Future<void> _pump(
  WidgetTester tester, {
  required List<ExerciseStrength> exercises,
  double? gain = 10,
  bool split = false,
  Timeframe frame = Timeframe.weeks4,
}) => pumpZ(
  tester,
  StrengthCurve(
    report: StrengthReport(
      exercises: exercises,
      together: exercises.isEmpty ? const [] : exercises.first.points,
      musclesWithData: const {},
      gainPercent: gain,
    ),
    frame: frame,
    today: today,
    controller: StrengthController()..showSplit(split),
  ),
);

ZLine _line(WidgetTester tester) => tester.widget<ZLine>(find.byType(ZLine));

void main() {
  testWidgets('shows the gain of all together', (tester) async {
    await _pump(tester, exercises: [strength('a'), strength('b')], gain: 13);

    expect(find.text('+13%'), findsOneWidget);
    expect(find.text('All exercises, in 4 weeks'), findsOneWidget);
    expect(
      find.text('Estimated one-rep max, from weight and reps'),
      findsOneWidget,
    );
    expect(_line(tester).others, isEmpty);
    expect(_line(tester).until, today);
  });

  testWidgets('ends the choice at the right edge', (tester) async {
    await _pump(tester, exercises: [strength('a'), strength('b')], gain: 13);

    final track = find.descendant(
      of: find.byType(ZSegments<bool>),
      matching: find.byType(IntrinsicHeight),
    );
    expect(
      tester.getRect(track).right,
      tester.getRect(find.byType(StrengthCurve)).right,
    );
    // Beside the gain, not below it.
    expect(
      tester.getRect(track).top,
      lessThan(tester.getRect(find.text('All exercises, in 4 weeks')).top),
    );
  });

  testWidgets('splits one exercise from none and from eleven', (tester) async {
    await _pump(tester, exercises: [strength('a', percent: 17)], split: true);
    expect(find.text('a, in 4 weeks'), findsOneWidget);
    expect(find.text('+17%'), findsOneWidget);
    expect(_line(tester).others, isEmpty);

    await _pump(
      tester,
      exercises: [for (var i = 0; i < 12; i++) strength('$i')],
      split: true,
    );
    expect(_line(tester).others, hasLength(11));
  });

  testWidgets('shows a loss', (tester) async {
    await _pump(tester, exercises: [strength('a', percent: -8)], gain: -8);

    expect(find.text('−8%'), findsOneWidget);
  });

  testWidgets('has no chart before anything was repeated', (tester) async {
    await _pump(
      tester,
      exercises: [
        strength('a', percent: null, ago: const [2]),
      ],
      gain: null,
    );

    expect(find.byType(ZLine), findsNothing);
    expect(find.text('Repeat an exercise first'), findsOneWidget);
  });

  testWidgets('says when the timeframe has no workout', (tester) async {
    await _pump(
      tester,
      exercises: [
        strength('a', ago: const [60, 30]),
      ],
      gain: 0,
      frame: Timeframe.days7,
    );

    expect(find.text('Not trained lately'), findsOneWidget);
    expect(find.byType(ZLine), findsOneWidget);
    expect(find.textContaining('%'), findsNothing);
  });

  testWidgets('All is named by where it began', (tester) async {
    await _pump(
      tester,
      exercises: [
        strength('a', ago: const [400, 2]),
      ],
      frame: Timeframe.all,
    );

    expect(find.text('All exercises, since November 2025'), findsOneWidget);
    expect(_line(tester).highlightFrom.isBefore(DateTime(2000)), isTrue);
  });
}
