import 'package:zenith/domain/calendar.dart';
import 'package:zenith/domain/cover.dart';
import 'package:zenith/domain/exercise.dart';
import 'package:zenith/domain/history.dart';
import 'package:zenith/domain/insights.dart';
import 'package:zenith/domain/lifted_report.dart';
import 'package:zenith/domain/muscle.dart';
import 'package:zenith/domain/plan.dart';

final liftedToday = DateTime(2026, 12, 22, 18);

ExerciseInfo lift(String name, Muscle? main) => ExerciseInfo(
  id: name,
  name: name,
  kind: ExerciseKind.strength,
  main: main,
  helpers: const [],
  equipment: Equipment.barbell,
);

final bench = lift('Bench press', Muscle.chest);
final squat = lift('Squat', Muscle.quads);
final row = lift('Row', Muscle.back);
final curl = lift('Curl', Muscle.biceps);

/// A workout with one set of one rep of each exercise.
PastWorkout lifted(int daysAgo, Map<ExerciseInfo, double> kg) => PastWorkout(
  id: '$daysAgo',
  name: 'Workout',
  style: CoverStyle.mosaic,
  color: CoverColor.orange,
  startedAt: daysBefore(liftedToday, daysAgo),
  minutes: 40,
  exercises: [
    for (final MapEntry(:key, :value) in kg.entries)
      PastExercise(
        id: key.id,
        exercise: key,
        sets: [
          const SetEntry.strength(reps: 10, kg: 20, kind: SetKind.warmUp),
          SetEntry.strength(reps: 1, kg: value),
        ],
      ),
  ],
);

LiftedReport liftedOf(Timeframe frame, List<PastWorkout> history) =>
    liftedReport(history, today: liftedToday, frame: frame);
