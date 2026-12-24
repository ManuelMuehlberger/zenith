import 'package:zenith/domain/calculations_lifetime.dart';
import 'package:zenith/domain/cover.dart';
import 'package:zenith/domain/exercise.dart';
import 'package:zenith/domain/history.dart';
import 'package:zenith/domain/insights.dart';
import 'package:zenith/domain/muscle.dart';
import 'package:zenith/domain/plan.dart';

final sunDay = DateTime(2026, 12, 22);

const _muscles = [Muscle.quads, Muscle.back, Muscle.chest, Muscle.biceps];

/// A workout every [every] days from [since] to [sunDay], three sets of each
/// layer with [kg].
LifetimeReport lifetime(
  DateTime? since, {
  int every = 2,
  double kg = 50,
  List<Muscle> muscles = _muscles,
}) => lifetimeReport([
  if (since != null)
    for (var day = since; !day.isAfter(sunDay); day = _later(day, every))
      PastWorkout(
        id: '$day',
        name: 'Workout',
        style: CoverStyle.mosaic,
        color: CoverColor.orange,
        startedAt: day,
        minutes: 40,
        exercises: [
          for (final muscle in muscles)
            PastExercise(
              id: muscle.name,
              exercise: ExerciseInfo(
                id: muscle.name,
                name: muscle.name,
                kind: ExerciseKind.strength,
                equipment: Equipment.barbell,
                main: muscle,
              ),
              sets: List.filled(3, SetEntry.strength(reps: 8, kg: kg)),
            ),
        ],
      ),
], today: sunDay);

DateTime _later(DateTime day, int days) =>
    DateTime(day.year, day.month, day.day + days);
