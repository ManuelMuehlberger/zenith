import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/calendar.dart';
import 'package:zenith/domain/cover.dart';
import 'package:zenith/domain/exercise.dart';
import 'package:zenith/domain/history.dart';
import 'package:zenith/domain/insights.dart';
import 'package:zenith/domain/muscle.dart';
import 'package:zenith/domain/plan.dart';
import 'package:zenith/domain/weight_lifted.dart';

final _today = DateTime(2026, 12, 22);

PastWorkout _workout(int daysAgo, double kg) => PastWorkout(
  id: '$daysAgo',
  planId: null,
  name: 'Push day',
  style: CoverStyle.values.first,
  color: CoverColor.orange,
  startedAt: daysBefore(_today, daysAgo),
  minutes: 30,
  exercises: [
    PastExercise(
      id: 'done',
      exercise: const ExerciseInfo(
        id: 'bench',
        name: 'Bench press',
        kind: ExerciseKind.strength,
        main: Muscle.chest,
        helpers: [],
        equipment: Equipment.barbell,
      ),
      sets: [SetEntry.strength(reps: 1, kg: kg)],
    ),
  ],
);

List<double> _parts(Timeframe frame, List<PastWorkout> workouts) =>
    weightLiftedParts(workouts, today: _today, frame: frame);

void main() {
  test('7 days have one part for each workout with weight', () {
    expect(
      _parts(Timeframe.days7, [
        _workout(5, 100),
        _workout(3, 0),
        _workout(0, 250),
      ]),
      [100, 250],
    );
  });

  test('4 weeks are added up in blocks of 7 days', () {
    expect(
      _parts(Timeframe.weeks4, [
        _workout(27, 1),
        _workout(21, 2),
        _workout(20, 4),
        _workout(7, 8),
        _workout(6, 16),
        _workout(0, 32),
      ]),
      [3, 4, 8, 48],
    );
  });

  test('6 months have six parts and empty ones are left out', () {
    expect(
      _parts(Timeframe.months6, [
        _workout(181, 1),
        _workout(152, 2),
        _workout(151, 4),
        _workout(0, 8),
      ]),
      [3, 4, 8],
    );
  });

  test('nothing lifted, and "All", have no parts', () {
    expect(_parts(Timeframe.days7, [_workout(1, 0)]), isEmpty);
    expect(_parts(Timeframe.weeks4, const []), isEmpty);
    expect(_parts(Timeframe.all, [_workout(1, 50)]), isEmpty);
  });
}
