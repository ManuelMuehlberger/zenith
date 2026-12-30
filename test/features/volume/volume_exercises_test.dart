import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/exercise.dart';
import 'package:zenith/domain/insights.dart';
import 'package:zenith/domain/muscle.dart';
import 'package:zenith/domain/profile.dart';
import 'package:zenith/features/volume/volume_exercises.dart';

import '../../helpers/redesign_checks.dart';

const _name = 'Single arm cable lateral raise with a very long name';

ExerciseVolume _done(String name, {double kg = 0, bool helps = false}) =>
    ExerciseVolume(
      exercise: ExerciseInfo(
        id: name,
        name: name,
        kind: ExerciseKind.strength,
        equipment: Equipment.cable,
        main: Muscle.shoulders,
      ),
      reps: 12.4,
      kg: kg,
      helps: helps,
    );

Future<void> _pump(
  WidgetTester tester, {
  List<ExerciseVolume> exercises = const [],
  Muscle? muscle,
  Timeframe frame = Timeframe.days7,
  bool oneWeek = false,
  VoidCallback? onShowAll,
  double textScale = 1,
}) => pumpZ(
  tester,
  VolumeExercises(
    report: VolumeReport(
      unit: VolumeUnit.reps,
      muscle: muscle,
      total: const VolumeAmount(value: 0, verdict: UsualVerdict.noComparison),
      byMuscle: const {},
      blocks: const [],
      exercises: exercises,
    ),
    frame: frame,
    oneWeek: oneWeek,
    weightUnit: WeightUnit.kg,
    onShowAll: onShowAll ?? () {},
  ),
  textScale: textScale,
);

void main() {
  testWidgets('shows sets and weight, without a weight of zero', (
    tester,
  ) async {
    await _pump(
      tester,
      exercises: [_done('Face pull', kg: 450, helps: true), _done('Plank')],
    );

    expect(find.text('12 reps'), findsNWidgets(2));
    expect(find.text('450 kg'), findsOneWidget);
    expect(find.text('0 kg'), findsNothing);
    expect(find.text('Helps, counts half'), findsOneWidget);
  });

  testWidgets('names the muscle and offers all again', (tester) async {
    var shown = 0;
    await _pump(
      tester,
      muscle: Muscle.back,
      frame: Timeframe.weeks4,
      onShowAll: () => shown++,
    );

    expect(find.text('Back'), findsOneWidget);
    expect(find.text('a week'), findsOneWidget);
    expect(find.text('Not trained in these 4 weeks'), findsOneWidget);
    // A button of its own, apart from the title of the card.
    expect(
      tester.getSemantics(find.bySemanticsLabel('Show all')).label,
      'Show all',
    );
    await tester.tap(find.text('Show all'));
    expect(shown, 1);
  });

  testWidgets('speaks of seven days for a single week', (tester) async {
    await _pump(tester, frame: Timeframe.months6, oneWeek: true);

    expect(find.text('a week'), findsNothing);
    expect(find.text('Not trained in these 7 days'), findsOneWidget);
  });

  testWidgets('puts the numbers below the name with large text', (
    tester,
  ) async {
    await _pump(tester, exercises: [_done(_name, kg: 12500)], textScale: 2);

    expect(tester.takeException(), isNull);
    // Neither unit can be left alone on a line.
    expect(find.text('12\u00a0reps, 12,500\u00a0kg'), findsOneWidget);
  });

  testWidgets('All is an average a week', (tester) async {
    await _pump(tester, frame: Timeframe.all);
    expect(find.text('a week'), findsOneWidget);
    expect(find.text('Not trained yet'), findsOneWidget);

    await _pump(tester, frame: Timeframe.all, oneWeek: true);
    expect(find.text('a week'), findsOneWidget);
    expect(find.text('Not trained in this time'), findsOneWidget);
  });

  testWidgets('the list of a part is named by it', (tester) async {
    await pumpZ(
      tester,
      VolumeExercises(
        report: const VolumeReport(
          unit: VolumeUnit.reps,
          muscle: Muscle.back,
          part: MusclePart.traps,
          total: VolumeAmount(value: 0, verdict: UsualVerdict.noComparison),
          byMuscle: {},
          blocks: [],
          exercises: [],
        ),
        frame: Timeframe.days7,
        oneWeek: false,
        weightUnit: WeightUnit.kg,
        onShowAll: () {},
      ),
    );

    expect(find.text('Traps'), findsOneWidget);
    expect(find.text('Show all'), findsOneWidget);
  });
}
