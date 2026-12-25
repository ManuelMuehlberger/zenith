import 'plan.dart';
import 'session.dart';

/// One exercise of the plan as it was when the workout was started from it.
// policy: allow-public-api part of what a running workout keeps of its plan.
typedef StartedExercise = ({String plannedId, String slug, int sets});

/// Where the exercises of a running workout came from, so that the finish page
/// can tell what was changed today. It is kept with the running workout.
// policy: allow-public-api kept by the session store and compared at the end.
class PlanTrace {
  const PlanTrace({
    required this.plan,
    this.holders = const {},
    this.left = const {},
    this.others = const {},
  });

  /// The plan of a workout that has just been started with [exercises]. A
  /// repeated one can hold other exercises than the plan, so they are matched
  /// by what they are, one after the other. What the workout never had is left
  /// out here, else it would count as removed today.
  factory PlanTrace.of(WorkoutPlan plan, List<SessionExercise> exercises) {
    final open = [...plan.exercises];
    final holders = <String, String>{};
    for (final exercise in exercises) {
      final at = open.indexWhere((p) => p.exercise.id == exercise.exercise.id);
      if (at >= 0) holders[exercise.id] = open.removeAt(at).id;
    }
    final matched = holders.values.toSet();
    return PlanTrace(
      plan: [
        for (final planned in plan.exercises)
          if (matched.contains(planned.id))
            (
              plannedId: planned.id,
              slug: planned.exercise.id,
              sets: planned.sets.length,
            ),
      ],
      holders: holders,
      others: {
        for (final planned in plan.exercises)
          if (matched.contains(planned.id) &&
              planned.sets.any((set) => set.kind != SetKind.normal))
            planned.id: (
              warmUps: _count(planned, SetKind.warmUp),
              windDowns: _count(planned, SetKind.windDown),
            ),
      },
    );
  }

  static int _count(PlannedExercise planned, SetKind kind) =>
      planned.sets.where((set) => set.kind == kind).length;

  factory PlanTrace.fromJson(Map<String, dynamic> json) => PlanTrace(
    plan: [
      for (final entry in json['plan'] as List<dynamic>)
        (
          plannedId: (entry as List<dynamic>)[0] as String,
          slug: entry[1] as String,
          sets: entry[2] as int,
        ),
    ],
    holders: Map<String, String>.from(json['holders'] as Map),
    left: Map<String, String>.from(json['left'] as Map),
    // A workout started by an earlier version had normal sets only.
    others: {
      for (final entry in (json['others'] as Map? ?? const {}).entries)
        entry.key as String: (
          warmUps: (entry.value as List<dynamic>)[0] as int,
          windDowns: (entry.value as List<dynamic>)[1] as int,
        ),
    },
  );

  final List<StartedExercise> plan;

  /// By the id of an exercise of the workout: the id of the planned one in whose
  /// place it stands. Ids stay here when an exercise is removed, so that an
  /// undone removal finds its place again.
  final Map<String, String> holders;

  /// How many of the sets of a planned exercise were warm-ups and wind-downs,
  /// by its id. Without an entry all were normal.
  final Map<String, ({int warmUps, int windDowns})> others;

  /// The same for exercises that were switched out after some sets, which stay
  /// in the workout next to their replacement.
  final Map<String, String> left;

  /// The exercise [newId] took the place of [oldId]. With [oldStays] the old
  /// one keeps its logged sets in the workout.
  PlanTrace switched(String oldId, String newId, {required bool oldStays}) {
    final origin = holders[oldId];
    if (origin == null) return this;
    return PlanTrace(
      plan: plan,
      holders: {...holders, newId: origin}..remove(oldId),
      left: {...left, if (oldStays) oldId: origin},
      others: others,
    );
  }

  Map<String, dynamic> toJson() => {
    'plan': [
      for (final entry in plan) [entry.plannedId, entry.slug, entry.sets],
    ],
    'holders': holders,
    'left': left,
    'others': {
      for (final MapEntry(:key, :value) in others.entries)
        key: [value.warmUps, value.windDowns],
    },
  };
}
