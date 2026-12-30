import 'dart:math';

import 'dumbbells.dart';
import 'exercise.dart';
import 'profile.dart';
import 'session.dart';
import 'weight_step.dart';
import 'wording.dart';

/// How much less can be chosen for the first workout after a break, in percent.
const lighterChoices = [0, 10, 20];

/// What is chosen until something else is.
const usualLighter = 10;

/// The offer of the first workout after a break: the days it was long, and how
/// much less is chosen.
typedef Lighter = ({int days, int percent});

/// [kg] less [percent], at the nearest weight [equipment] can have. Never more
/// than [kg], and [kg] itself where there is nothing below it.
// policy: allow-public-api the rounding, tested on its own.
double lighterKg(
  double kg, {
  required int percent,
  required Equipment equipment,
  required WeightUnit unit,
  Dumbbells? dumbbells,
}) {
  if (percent == 0 || kg <= 0) return kg;
  final grid = weightGrid(equipment, unit, dumbbells: dumbbells);
  final shown = shownWeight(kg, unit);
  var next = grid.valueAt(
    grid.positionOf(shown * (100 - percent) / 100).roundToDouble(),
  );
  // A bar that was loaded does not get lighter than the usual empty one.
  if (equipment == Equipment.barbell) {
    next = max(next, min(shown, barWeight(unit)));
  }
  return next <= 0 || next >= shown ? kg : next / weightIn(1, unit);
}

/// Weight that helps stays: more help is another thing than less weight.
bool _canLighten(ExerciseInfo exercise) =>
    exercise.kind == ExerciseKind.strength && !exercise.weightHelps;

/// Whether there is something to offer: nothing is logged yet and a set to
/// come has a weight.
bool offersLighter(RunningWorkout workout) {
  final sets = [for (final exercise in workout.exercises) ...exercise.sets];
  return sets.every((set) => set.logged == null) &&
      workout.exercises.any(
        (exercise) =>
            _canLighten(exercise.exercise) &&
            exercise.sets.any((set) => set.planned.kg > 0),
      );
}

/// [workout] with [percent] less on the sets to come. A weight entered by hand
/// stays, and so does one taken over from a logged set, which is what was
/// really lifted.
RunningWorkout lighterWorkout(
  RunningWorkout workout, {
  required int percent,
  required WeightUnit unit,
  Dumbbells? dumbbells,
}) {
  if (percent == 0) return workout;

  SessionExercise lighten(SessionExercise exercise) {
    var lifted = false;
    SessionSet set(SessionSet set) {
      if (set.logged != null) {
        lifted = lifted || set.kind.isMeasured;
        return set;
      }
      final takesOver =
          lifted && exercise.takesOverWeight && set.kind.isMeasured;
      if (set.hasOwnWeight || takesOver) return set;
      final kg = lighterKg(
        set.planned.kg,
        percent: percent,
        equipment: exercise.exercise.equipment,
        unit: unit,
        dumbbells: dumbbells,
      );
      return set.withPlanned(set.planned.copyWith(kg: kg));
    }

    return exercise.withSets(List.unmodifiable(exercise.sets.map(set)));
  }

  return workout.withExercises(
    List.unmodifiable([
      for (final exercise in workout.exercises)
        _canLighten(exercise.exercise) ? lighten(exercise) : exercise,
    ]),
  );
}
