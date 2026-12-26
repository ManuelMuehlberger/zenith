import 'dart:math';

import 'dumbbells.dart';
import 'exercise.dart';
import 'history.dart';
import 'plan.dart';
import 'profile.dart';
import 'weight_step.dart';
import 'wording.dart';

// What a set starts with and what is its goal. The running workout, the plan
// sheet, the short texts and the live card all go by this.

/// One set of a plan as it starts next time.
// policy: allow-public-api what [setStarts] answers.
class SetStart {
  const SetStart({
    required this.start,
    required this.goalReps,
    this.isPlanned = false,
  });

  /// What the fields show at first.
  final SetEntry start;

  /// The planned reps, the lower number where the exercise climbs. The goal
  /// weight is that of [start].
  final int goalReps;

  /// Whether the planned weight is the one used: it is fixed, or there is no
  /// last time.
  final bool isPlanned;
}

/// The same weight, as far as anyone can read it.
bool _sameWeight(double a, double b, WeightUnit unit) =>
    shownWeight(a, unit) == shownWeight(b, unit);

/// One step above [kg].
double stepUp(
  double kg,
  Equipment equipment,
  WeightUnit unit, {
  Dumbbells? dumbbells,
}) {
  final grid = weightGrid(equipment, unit, dumbbells: dumbbells);
  final next = min(grid.next(shownWeight(kg, unit), 1), heaviestShown);
  return next / weightIn(1, unit);
}

/// What the sets of a strength exercise start with. [last] holds the logged
/// sets of last time, [topReps] the upper number of reps of one that climbs.
///
/// Each set goes with the one of the same kind and number last time. A further
/// normal set goes with the last normal one, a further warm-up or wind-down
/// starts as planned.
List<SetStart> setStarts(
  List<SetEntry> sets, {
  required WeightWay way,
  required int? topReps,
  required List<SetEntry> last,
  required Equipment equipment,
  required WeightUnit unit,
  Dumbbells? dumbbells,
}) {
  final kinds = [for (final set in sets) set.kind];
  final normal = measuredSets(last);
  final climbs =
      way == WeightWay.climbs &&
      topReps != null &&
      sets.indexed.every((e) {
        if (!e.$2.kind.isMeasured) return true;
        final before = sameSetOf(last, kinds, e.$1);
        return before != null && before.reps >= max(topReps, e.$2.reps);
      });

  SetStart of(int index) {
    final set = sets[index];
    final before =
        sameSetOf(last, kinds, index) ??
        (set.kind.isMeasured ? normal.lastOrNull : null);
    if (before == null || set.seconds > 0) {
      return SetStart(start: set, goalReps: set.reps, isPlanned: true);
    }
    SetStart start({
      required double kg,
      required int reps,
      bool fixed = false,
    }) => SetStart(
      start: set.copyWith(kg: kg, reps: reps),
      goalReps: set.reps,
      isPlanned: fixed,
    );
    if (!set.kind.isMeasured) return start(kg: before.kg, reps: before.reps);
    if (way == WeightWay.fixed) {
      final kg = set.kg > 0 || equipment == Equipment.bodyweight
          ? set.kg
          : before.kg;
      final same = _sameWeight(kg, before.kg, unit);
      return start(kg: kg, reps: same ? before.reps : set.reps, fixed: true);
    }
    // Nothing added to the body is not made heavier on its own.
    if (climbs && !(equipment == Equipment.bodyweight && before.kg == 0)) {
      final kg = stepUp(before.kg, equipment, unit, dumbbells: dumbbells);
      return start(kg: kg, reps: set.reps);
    }
    return start(kg: before.kg, reps: before.reps);
  }

  return [for (var i = 0; i < sets.length; i++) of(i)];
}

/// Which of the workouts that had an exercise counts as last time, out of
/// those newest first: one started from the same plan with a normal set, else
/// any with one. Only if there is none, one with warm-ups or wind-downs.
T? pickLastOf<T>(
  Iterable<T> newestFirst, {
  required bool Function(T workout) samePlan,
  required bool Function(T workout) isMeasured,
  required bool Function(T workout) isEmpty,
}) {
  final done = [
    for (final workout in newestFirst)
      if (!isEmpty(workout)) workout,
  ];
  final measured = done.where(isMeasured).toList();
  final from = measured.isEmpty ? done : measured;
  return from.where(samePlan).firstOrNull ?? from.firstOrNull;
}

/// The sets of [exerciseId] of last time in [history], newest first, for a
/// workout started from [planId].
List<SetEntry> lastTime(
  List<PastWorkout> history,
  String exerciseId, {
  String? planId,
}) =>
    pickLastOf(
      [
        for (final workout in history)
          (
            planId: workout.planId,
            sets: [
              for (final done in workout.exercises)
                if (done.exercise.id == exerciseId) ...done.sets,
            ],
          ),
      ],
      samePlan: (workout) => planId != null && workout.planId == planId,
      isMeasured: (workout) => workout.sets.any((set) => set.kind.isMeasured),
      isEmpty: (workout) => workout.sets.isEmpty,
    )?.sets ??
    const [];

/// [nextSets] of a plan with this [history].
typedef NextSets =
    List<SetEntry> Function(String planId, PlannedExercise planned);

NextSets nextSetsOf(
  List<PastWorkout> history,
  WeightUnit unit, {
  Dumbbells? dumbbells,
}) =>
    (planId, planned) => nextSets(
      planned,
      last: lastTime(history, planned.exercise.id, planId: planId),
      unit: unit,
      dumbbells: dumbbells,
    );

/// The sets of [planned] with the weight of next time, for a short text such as
/// `4 × 8 to 12, 80 kg`. Reps stay as planned.
List<SetEntry> nextSets(
  PlannedExercise planned, {
  required List<SetEntry> last,
  required WeightUnit unit,
  Dumbbells? dumbbells,
}) {
  if (planned.exercise.kind == ExerciseKind.cardio) return planned.sets;
  final starts = setStarts(
    planned.sets,
    way: planned.way,
    topReps: planned.range,
    last: last,
    equipment: planned.exercise.equipment,
    unit: unit,
    dumbbells: dumbbells,
  );
  return [
    for (final (index, set) in planned.sets.indexed)
      set.copyWith(kg: starts[index].start.kg),
  ];
}
