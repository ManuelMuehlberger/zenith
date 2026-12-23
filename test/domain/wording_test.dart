import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/cover.dart';
import 'package:zenith/domain/exercise.dart';
import 'package:zenith/domain/history.dart';
import 'package:zenith/domain/insights.dart';
import 'package:zenith/domain/plan.dart';
import 'package:zenith/domain/profile.dart';
import 'package:zenith/domain/wording.dart';

void main() {
  test('wording is not written yet', () {
    final today = DateTime(2026, 12, 22);
    const unit = WeightUnit.kg;
    const change = ExerciseChange(
      exercise: PastExercise(
        id: 'e',
        exercise: ExerciseInfo(
          id: 'bench',
          name: 'Bench press',
          kind: ExerciseKind.strength,
          equipment: Equipment.barbell,
        ),
        sets: [],
      ),
      sets: [],
    );
    const plan = WorkoutPlan(
      id: 'p',
      name: 'Push day',
      style: CoverStyle.mosaic,
      color: CoverColor.orange,
    );

    for (final wording in <Object? Function()>[
      () => weightText(1, unit),
      () => setsText([], unit),
      () => setText(const SetEntry(), unit),
      () => dayText(today, today),
      () => clockText(Duration.zero),
      () => hoursText(1),
      () => changeText(change, unit),
      () => verdictText(UsualVerdict.usual),
      () => plannedMinutes(plan),
    ]) {
      expect(wording, throwsUnimplementedError);
    }
  });
}
