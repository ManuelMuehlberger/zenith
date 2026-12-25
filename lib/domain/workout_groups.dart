import 'history.dart';

/// The times of one workout in the history.
// policy: allow-public-api what the history page filters by.
class WorkoutGroup {
  const WorkoutGroup({required this.latest, required this.ids});

  /// The newest of its times, whose name and cover stand for all of them.
  final PastWorkout latest;

  /// The ids of all its times.
  final Set<String> ids;

  int get times => ids.length;
  String get name => latest.name;
}

/// The workouts of [history], newest first, grouped: what was done from the
/// same plan belongs together, also after it was renamed, and so does what has
/// the same name, also when the plan was deleted or there never was one. The
/// most done come first, among equals the latest.
List<WorkoutGroup> workoutGroups(List<PastWorkout> history) {
  final parents = <String, String>{};
  String root(String key) {
    var node = key;
    while (parents[node] != null) {
      final next = parents[node]!;
      // Halves the way for the next time.
      if (parents[next] case final after?) parents[node] = after;
      node = next;
    }
    return node;
  }

  void join(String a, String b) {
    final (first, second) = (root(a), root(b));
    if (first != second) parents[second] = first;
  }

  for (final workout in history) {
    final name = 'name ${workout.name}';
    // A repeated workout without a plan names the one it repeats as its plan.
    join(name, 'plan ${workout.id}');
    if (workout.planId case final plan?) join(name, 'plan $plan');
  }
  final members = <String, List<PastWorkout>>{};
  for (final workout in history) {
    members.putIfAbsent(root('name ${workout.name}'), () => []).add(workout);
  }
  return [
    for (final times in members.values)
      WorkoutGroup(
        latest: times.reduce(
          (a, b) => b.startedAt.isAfter(a.startedAt) ? b : a,
        ),
        ids: {for (final time in times) time.id},
      ),
  ]..sort((a, b) {
    if (a.times != b.times) return b.times - a.times;
    return b.latest.startedAt.compareTo(a.latest.startedAt);
  });
}
