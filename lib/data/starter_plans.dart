import '../domain/plan.dart';

/// A ready-made workout. Weights start at 0, the user knows their own.
// policy: allow-public-api one of the ready-made workouts.
typedef StarterWorkout = ({
  String name,
  List<({String slug, int sets, int reps})> exercises,
});

({String slug, int sets, int reps}) _e(String slug, int sets, int reps) =>
    (slug: slug, sets: sets, reps: reps);

/// The ready-made workouts, with exercises of the bundled list.
// policy: allow-public-api the content of the starter plans.
final Map<StarterPlan, List<StarterWorkout>> starterPlans = {
  StarterPlan.pushPullLegs: [
    (
      name: 'Push day',
      exercises: [
        _e('bench-press', 4, 8),
        _e('overhead-press', 3, 8),
        _e('incline-dumbbell-press', 3, 10),
        _e('dumbbell-lateral-raise', 3, 12),
        _e('tricep-pushdown-with-rope', 3, 12),
      ],
    ),
    (
      name: 'Pull day',
      exercises: [
        _e('barbell-row', 4, 8),
        _e('lat-pulldown-with-pronated-grip', 3, 10),
        _e('face-pull', 3, 15),
        _e('barbell-curl', 3, 10),
        _e('hammer-curl', 3, 12),
      ],
    ),
    (
      name: 'Leg day',
      exercises: [
        _e('squat', 4, 8),
        _e('romanian-deadlift', 3, 10),
        _e('leg-press', 3, 12),
        _e('lying-leg-curl', 3, 12),
        _e('standing-calf-raise', 4, 12),
      ],
    ),
  ],
  StarterPlan.fullBody: [
    (
      name: 'Full body A',
      exercises: [
        _e('squat', 3, 8),
        _e('bench-press', 3, 8),
        _e('barbell-row', 3, 8),
        _e('dumbbell-lateral-raise', 3, 12),
        _e('barbell-curl', 2, 12),
      ],
    ),
    (
      name: 'Full body B',
      exercises: [
        _e('deadlift', 3, 5),
        _e('overhead-press', 3, 8),
        _e('lat-pulldown-with-pronated-grip', 3, 10),
        _e('leg-press', 3, 10),
        _e('tricep-pushdown-with-rope', 2, 12),
      ],
    ),
  ],
  StarterPlan.upperLower: [
    (
      name: 'Upper body',
      exercises: [
        _e('bench-press', 4, 8),
        _e('barbell-row', 4, 8),
        _e('overhead-press', 3, 10),
        _e('lat-pulldown-with-pronated-grip', 3, 10),
        _e('barbell-curl', 3, 12),
        _e('tricep-pushdown-with-rope', 3, 12),
      ],
    ),
    (
      name: 'Lower body',
      exercises: [
        _e('squat', 4, 8),
        _e('romanian-deadlift', 3, 10),
        _e('leg-press', 3, 12),
        _e('lying-leg-curl', 3, 12),
        _e('standing-calf-raise', 4, 12),
      ],
    ),
  ],
};
