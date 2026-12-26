import 'dart:math';

import '../models/user_data.dart';
import '../models/workout.dart';
import '../models/workout_exercise.dart';
import '../models/workout_folder.dart';
import '../models/workout_set.dart';
import '../models/workout_template.dart';
import '../services/dao/plan_dao.dart';

// policy: allow-public-api what the generator writes.
typedef DebugExercise = WorkoutExercise;

/// Two years of made up training.
// policy: allow-public-api what the generator writes.
typedef DebugHistory = ({
  List<WorkoutFolder> folders,
  List<StoredPlan> plans,

  /// Completed, oldest first.
  List<Workout> workouts,
  List<WeightEntry> weights,
});

/// How an exercise is trained: what it starts with in kg, how much of that it
/// gains in two years and the steps of its weight. Cardio has no weight.
typedef _Move = ({
  String slug,
  double start,
  double gain,
  double step,
  bool cardio,
});

_Move _lift(String slug, double start, double step, [double gain = 0.5]) =>
    (slug: slug, start: start, gain: gain, step: step, cardio: false);

_Move _bodyweight(String slug) => _lift(slug, 0, 2.5, 0);

_Move _cardio(String slug) =>
    (slug: slug, start: 0, gain: 0, step: 1, cardio: true);

typedef _Plan = ({
  String name,
  String style,
  String color,
  bool inFolder,
  List<_Move> moves,
});

const _folder = 'Push pull legs';

final _plans = <_Plan>[
  (
    name: 'Push',
    style: 'mosaic',
    color: 'orange',
    inFolder: true,
    moves: [
      _lift('bench-press', 50, 2.5, 0.6),
      _lift('incline-dumbbell-press', 16, 2),
      _lift('seated-dumbbell-shoulder-press', 12, 2),
      _lift('tricep-pushdown-with-rope', 20, 2.5),
      _lift('dumbbell-lateral-raise', 7, 1, 0.4),
    ],
  ),
  (
    name: 'Pull',
    style: 'horizon',
    color: 'night',
    inFolder: true,
    moves: [
      _lift('deadlift', 80, 2.5, 0.7),
      // Starts without added weight and gets some.
      _lift('pull-up', -5, 2.5, -4),
      _lift('lat-pulldown-with-pronated-grip', 40, 5),
      _lift('seated-machine-row', 40, 5),
      _lift('dumbbell-curl', 9, 1),
    ],
  ),
  (
    name: 'Legs',
    style: 'rings',
    color: 'steel',
    inFolder: true,
    moves: [
      _lift('squat', 60, 2.5, 0.7),
      _lift('leg-press', 100, 5, 0.8),
      _lift('leg-extension', 35, 5),
      _lift('seated-leg-curl', 30, 5),
      _lift('seated-calf-raise', 30, 2.5),
    ],
  ),
  (
    name: 'Full body',
    style: 'bloom',
    color: 'peach',
    inFolder: false,
    moves: [
      _lift('overhead-press', 30, 2.5),
      _lift('barbell-row', 40, 2.5),
      _lift('hack-squat-machine', 50, 5),
      _bodyweight('push-up'),
      _bodyweight('crunch'),
    ],
  ),
  (
    name: 'Cardio and core',
    style: 'mosaic',
    color: 'white',
    inFolder: false,
    moves: [
      _cardio('stationary-bike'),
      _cardio('rowing-machine'),
      _bodyweight('hanging-leg-raise'),
      _bodyweight('crunch'),
    ],
  ),
];

const _notes = [
  'Felt strong today',
  'Slept badly',
  'New best on the first lift',
  'Short on time',
  'Gym was full',
  'Easy day after a long week',
];

/// The days of a week with 3 or 4 workouts, from its first day on.
const _weeks = [
  [0, 2, 4],
  [0, 2, 5],
  [1, 3, 5],
  [0, 1, 3, 5],
  [0, 2, 3, 5],
];

const _length = 104;

/// Weeks of holidays and illness.
const _breaks = {17, 30, 31, 32, 55, 70, 83, 84};

/// The same history for the same [today]. Exercises whose id is not in [known]
/// are left out.
// policy: allow-public-api tested on its own.
DebugHistory buildDebugHistory({
  required DateTime today,
  required Set<String> known,
  int seed = 7,
}) => _Builder(Random(seed), today, known).build();

class _Builder {
  _Builder(this.random, this.today, this.known);
  final Random random;
  final DateTime today;
  final Set<String> known;

  final folder = WorkoutFolder(name: _folder);
  late final templates = [
    for (final plan in _plans)
      WorkoutTemplate(
        name: plan.name,
        folderId: plan.inFolder ? folder.id : null,
        coverStyle: plan.style,
        coverColor: plan.color,
      ),
  ];

  /// The exercises of the last workout of each plan, which it then asks for.
  final last = <int, List<WorkoutExercise>>{};

  List<_Move> movesOf(int plan) => [
    for (final move in _plans[plan].moves)
      if (known.contains(move.slug)) move,
  ];

  /// Days are counted on the calendar, so that a change of the clocks does not
  /// move them.
  DateTime day(int ago, [int hour = 0, int minute = 0]) =>
      DateTime(today.year, today.month, today.day - ago, hour, minute);

  DebugHistory build() {
    final workouts = <Workout>[];
    var turn = 0;
    for (var week = 0; week < _length; week++) {
      final usual = _weeks[random.nextInt(_weeks.length)];
      // The last week ends the day before today.
      final days = week == _length - 1 ? const [0, 2, 4, 6] : usual;
      if (_breaks.contains(week)) continue;
      for (final offset in days) {
        final ago = (_length - week) * 7 - offset;
        final workout = _workout(turn++ % _plans.length, ago, week / _length);
        if (workout != null) workouts.add(workout);
      }
    }
    return (
      folders: [folder],
      plans: [
        for (var plan = 0; plan < _plans.length; plan++)
          (template: templates[plan], exercises: _planned(plan)),
      ],
      workouts: workouts,
      weights: _weights(),
    );
  }

  Workout? _workout(int plan, int ago, double done) {
    final template = templates[plan];
    final start = day(
      ago,
      const [7, 12, 18][random.nextInt(3)],
      random.nextInt(60),
    );
    final id = Workout(name: template.name).id;
    final exercises = [
      for (final (index, move) in movesOf(plan).indexed)
        _exercise(id, index, move, done),
    ];
    if (exercises.isEmpty) return null;
    last[plan] = exercises;
    return Workout(
      id: id,
      name: template.name,
      coverStyle: template.coverStyle,
      coverColor: template.coverColor,
      templateId: template.id,
      status: WorkoutStatus.completed,
      startedAt: start,
      completedAt: start.add(Duration(minutes: 40 + random.nextInt(36))),
      mood: random.nextInt(10) < 7 ? _mood() : null,
      notes: random.nextInt(12) == 0
          ? _notes[random.nextInt(_notes.length)]
          : null,
      exercises: exercises,
    );
  }

  /// 1 (Bad) once in a while, the others about as often as each other.
  int _mood() => random.nextInt(20) == 0 ? 1 : 2 + random.nextInt(4);

  /// The weight of a set [done] of the way: slow progress with good and bad
  /// days, and a lighter week every ten weeks.
  double _weight(_Move move, double done) {
    final grown = move.start * (1 + move.gain * done);
    final easy = (done * _length).round() % 10 == 8 ? 0.9 : 1.0;
    final form = 0.97 + random.nextDouble() * 0.06;
    final steps = (grown * easy * form / move.step).round();
    return max(0, steps * move.step);
  }

  WorkoutExercise _exercise(
    String workoutId,
    int index,
    _Move move,
    double done,
  ) {
    final exercise = WorkoutExercise(
      workoutId: workoutId,
      exerciseSlug: move.slug,
      orderIndex: index,
    );
    final kg = move.cardio ? 0.0 : _weight(move, done);
    final reps = 6 + random.nextInt(5);
    // Now and then the sets go up, or the last one is lighter.
    final shape = random.nextInt(10);
    double weightOf(int set, int count) {
      if (kg == 0) return 0;
      if (shape == 0) return max(0, kg - (count - 1 - set) * move.step);
      return shape == 1 && set == count - 1 ? max(0, kg - move.step) : kg;
    }

    final count = move.cardio ? 1 : 3 + random.nextInt(2);
    return exercise.copyWith(
      sets: [
        for (var set = 0; set < count; set++)
          move.cardio
              ? _cardioSet(exercise.id, done)
              : _liftSet(exercise.id, set, reps, weightOf(set, count)),
      ],
    );
  }

  WorkoutSet _liftSet(String exerciseId, int index, int reps, double kg) =>
      WorkoutSet(
        workoutExerciseId: exerciseId,
        setIndex: index,
        targetReps: reps,
        targetWeight: kg,
        targetRestSeconds: 120,
        actualReps: max(1, reps - (random.nextInt(5) == 0 ? 1 : 0)),
        actualWeight: kg,
        isCompleted: true,
      );

  WorkoutSet _cardioSet(String exerciseId, double done) {
    final seconds = 600 + (done * 600).round() + random.nextInt(5) * 60;
    final level = 4 + (done * 4).round() + random.nextInt(2);
    return WorkoutSet(
      workoutExerciseId: exerciseId,
      setIndex: 0,
      targetDurationSeconds: seconds,
      targetDifficulty: level,
      actualDurationSeconds: seconds,
      actualDifficulty: level,
      isCompleted: true,
    );
  }

  /// What the plan asks for: what was logged last.
  List<WorkoutExercise> _planned(int plan) => [
    for (final done in last[plan] ?? const <WorkoutExercise>[])
      _asPlanned(templates[plan].id, done),
  ];

  WorkoutExercise _asPlanned(String templateId, WorkoutExercise done) {
    final exercise = WorkoutExercise(
      workoutTemplateId: templateId,
      exerciseSlug: done.exerciseSlug,
      orderIndex: done.orderIndex,
    );
    return exercise.copyWith(
      sets: [
        for (final set in done.sets)
          WorkoutSet(
            workoutExerciseId: exercise.id,
            setIndex: set.setIndex,
            targetReps: set.targetReps,
            targetWeight: set.targetWeight,
            targetRestSeconds: set.targetRestSeconds,
            targetDurationSeconds: set.targetDurationSeconds,
            targetDifficulty: set.targetDifficulty,
          ),
      ],
    );
  }

  /// About every fifth day, from 84 kg slowly down to 79.
  List<WeightEntry> _weights() => [
    for (var ago = _length * 7; ago > 0; ago -= 4 + random.nextInt(3))
      WeightEntry.madeUp(
        timestamp: day(ago, 7, 30),
        value:
            ((79 + 5 * ago / (_length * 7) + random.nextDouble() - 0.5) * 10)
                .round() /
            10,
      ),
  ];
}
