import 'package:zenith/domain/cover.dart';
import 'package:zenith/domain/exercise.dart';
import 'package:zenith/domain/history.dart';
import 'package:zenith/domain/plan.dart';

// Small workouts for the rules.

ExerciseInfo info(String id, {Equipment equipment = Equipment.barbell}) =>
    ExerciseInfo(
      id: id,
      name: id,
      kind: ExerciseKind.strength,
      equipment: equipment,
    );

/// One set.
List<SetEntry> sets(double kg, [int reps = 5]) => [
  SetEntry.strength(reps: reps, kg: kg),
];

PastWorkout workout(
  DateTime start,
  Map<ExerciseInfo, List<SetEntry>> exercises, {
  String? plan,
  String? id,
}) => PastWorkout(
  id: id ?? '$start',
  planId: plan,
  name: 'Workout',
  style: CoverStyle.mosaic,
  color: CoverColor.orange,
  startedAt: start,
  minutes: 40,
  exercises: [
    for (final MapEntry(key: exercise, value: done) in exercises.entries)
      PastExercise(id: exercise.id, exercise: exercise, sets: done),
  ],
);
