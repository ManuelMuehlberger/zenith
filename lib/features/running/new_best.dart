import 'dart:math';

import '../../domain/calculations_records.dart';
import '../../domain/exercise.dart';
import '../../domain/insights.dart';
import '../../domain/plan.dart';
import '../../domain/profile.dart';
import '../../domain/session.dart';
import '../../domain/wording.dart';
import 'running_controller.dart';

// The new bests of the running workout. All of it is read from the workout, so
// that a corrected or removed set takes its medal away.

/// A logged set that is a new best.
// policy: allow-public-api what the break card shows
class BreakBest {
  const BreakBest({
    required this.logged,
    required this.exerciseId,
    required this.exercise,
    required this.entry,
    required this.before,
    required this.weight,
    required this.unit,
  });
  final LoggedSet logged;

  /// The entry of the workout that has the set.
  final String exerciseId;
  final ExerciseInfo exercise;
  final SetEntry entry;

  /// The best of the saved workouts.
  final ExerciseBest before;

  /// `62.5 kg`
  final String weight;
  final WeightUnit unit;
}

/// The new best the break of [rest] is for: the set logged right before it, if
/// it is heavier than the saved best and than every set logged before it.
BreakBest? breakBest(RunningController controller, RestTimer? rest) {
  final logged = controller.lastLogged;
  final workout = controller.workout;
  if (rest == null || logged == null || workout == null) return null;
  logged.restStartedAt ??= rest.startedAt;
  logged.shownOn ??= workout.currentExerciseId;
  if (logged.restStartedAt != rest.startedAt) return null;
  for (final exercise in workout.exercises) {
    final set = exercise.sets.where((s) => s.id == logged.setId).firstOrNull;
    final entry = set?.logged;
    if (entry == null) continue;
    final info = exercise.exercise;
    final before = controller.bestOf(info.id);
    if (info.kind == ExerciseKind.cardio || before == null) return null;
    if (!set!.kind.isMeasured) return null;
    final top = max(before.kg, _heaviest(workout, info.id, until: set.id));
    if (!isNewBest(entry.kg, top, controller.unit)) return null;
    return BreakBest(
      logged: logged,
      exerciseId: exercise.id,
      exercise: info,
      entry: entry,
      before: before,
      unit: controller.unit,
      weight: weightText(entry.kg, controller.unit, equipment: info.equipment),
    );
  }
  return null;
}

/// The heaviest logged weight of an exercise in [workout]. In the entry that
/// has the set [until], only the sets before it count. The set [without] never
/// counts.
double _heaviest(
  RunningWorkout workout,
  String exerciseId, {
  String? until,
  String? without,
}) {
  var top = 0.0;
  for (final exercise in workout.exercises) {
    if (exercise.exercise.id != exerciseId) continue;
    for (final set in exercise.sets) {
      if (set.id == until) break;
      if (set.id != without && set.kind.isMeasured) {
        top = max(top, set.logged?.kg ?? 0);
      }
    }
  }
  return top;
}

/// What the card says below the name while [set] has the fields: the best, or
/// that the weight on the wheel beats it. Null without a best and with reps
/// only.
({String text, bool isNew, double kg, int count})? bestHint(
  RunningController controller,
  SessionExercise exercise,
  SessionSet set,
) {
  final info = exercise.exercise;
  final before = controller.bestOf(info.id);
  final workout = controller.workout;
  if (before == null || workout == null) return null;
  final kg = controller.entryOf(set).kg;
  if (kg == 0) return null;
  // A warm-up or wind-down is no new best. It keeps the best below the name.
  final counted = set.kind.isMeasured;
  final top = max(
    before.kg,
    _heaviest(workout, info.id, without: counted ? set.id : null),
  );
  final isNew = counted && isNewBest(kg, top, controller.unit);
  if (!isNew && top == 0) return null;
  final best = weightText(top, controller.unit, equipment: info.equipment);
  return (
    text: isNew ? 'New best' : 'Best $best',
    isNew: isNew,
    kg: kg,
    count: before.count + 1,
  );
}
