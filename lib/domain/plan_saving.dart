import 'plan.dart';
import 'stores.dart';

/// What a workout without a name is called.
const unnamed = 'Workout';

/// The name of [plan] as it is stored and shown in notes.
// policy: allow-public-api the workout page and the plan store name alike.
String nameToSave(WorkoutPlan plan) =>
    plan.name.trim().isEmpty ? unnamed : plan.name.trim();

// policy: allow-public-api corrections of past sets compare them too.
bool sameSets(List<SetEntry> a, List<SetEntry> b) =>
    a.length == b.length &&
    a.indexed.every((e) {
      final other = b[e.$1];
      return e.$2.reps == other.reps &&
          e.$2.kg == other.kg &&
          e.$2.seconds == other.seconds &&
          e.$2.level == other.level &&
          e.$2.kind == other.kind;
    });

/// Whether [a] and [b] say the same about the name, the cover and the
/// exercises. The folder is not looked at.
// policy: allow-public-api the workout page and the plan store compare alike.
bool samePlan(WorkoutPlan a, WorkoutPlan b) =>
    nameToSave(a) == nameToSave(b) &&
    a.style == b.style &&
    a.color == b.color &&
    a.coverImage == b.coverImage &&
    a.exercises.length == b.exercises.length &&
    a.exercises.indexed.every((e) {
      final other = b.exercises[e.$1];
      return e.$2.id == other.id &&
          e.$2.exercise.id == other.exercise.id &&
          e.$2.restSeconds == other.restSeconds &&
          e.$2.way == other.way &&
          e.$2.range == other.range &&
          sameSets(e.$2.sets, other.sets);
    });

/// The plan of [store] with [id], or null.
// policy: allow-public-api read by the workout page and the plan store.
WorkoutPlan? storedPlan(PlanStore store, String id) {
  for (final plan in store.plans) {
    if (plan.id == id) return plan;
  }
  return null;
}

/// [plan] as it is stored: with a name, and in its folder if that is still
/// there.
// policy: allow-public-api written by the workout page and the plan store.
WorkoutPlan planToSave(PlanStore store, WorkoutPlan plan) => WorkoutPlan(
  id: plan.id,
  name: nameToSave(plan),
  style: plan.style,
  color: plan.color,
  coverImage: plan.coverImage,
  exercises: plan.exercises,
  folderId: store.folders.any((f) => f.id == plan.folderId)
      ? plan.folderId
      : null,
  lastDone: plan.lastDone,
);
