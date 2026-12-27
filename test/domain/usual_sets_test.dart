import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/cover.dart';
import 'package:zenith/domain/exercise.dart';
import 'package:zenith/domain/history.dart';
import 'package:zenith/domain/muscle.dart';
import 'package:zenith/domain/plan.dart';
import 'package:zenith/domain/usual_sets.dart';

final _today = DateTime(2026, 12, 27, 18);

ExerciseInfo _lift(String id, [Muscle? main]) => ExerciseInfo(
  id: id,
  name: id,
  kind: ExerciseKind.strength,
  equipment: Equipment.barbell,
  main: main,
);

final _bench = _lift('bench', Muscle.chest);
final _incline = _lift('incline', Muscle.chest);
final _squat = _lift('squat', Muscle.quads);
final _curl = _lift('curl', Muscle.biceps);
const _bike = ExerciseInfo(
  id: 'bike',
  name: 'Bike',
  kind: ExerciseKind.cardio,
  equipment: Equipment.machine,
);

/// Normal sets with these [reps].
List<SetEntry> _sets(
  List<int> reps, {
  List<int> warmUps = const [],
  List<int> windDowns = const [],
}) => [
  for (final r in warmUps)
    SetEntry.strength(reps: r, kg: 20, kind: SetKind.warmUp),
  for (final r in reps) SetEntry.strength(reps: r, kg: 60),
  for (final r in windDowns)
    SetEntry.strength(reps: r, kg: 30, kind: SetKind.windDown),
];

PastExercise _done(
  ExerciseInfo exercise,
  List<SetEntry> sets, {
  int? rest,
  int? planned,
}) => PastExercise(
  id: exercise.id,
  exercise: exercise,
  sets: sets,
  restSeconds: rest,
  plannedSets: planned,
);

/// Weekly workouts, the newest first, the last one [since] days ago.
List<PastWorkout> _weekly(List<List<PastExercise>> workouts, {int since = 3}) =>
    [
      for (final (index, exercises) in workouts.indexed)
        PastWorkout(
          id: '$index',
          name: 'Workout',
          style: CoverStyle.rings,
          color: CoverColor.orange,
          startedAt: _today.subtract(Duration(days: since + 7 * index)),
          minutes: 45,
          exercises: exercises,
        ),
    ];

/// [times] times [exercise] with these sets.
List<List<PastExercise>> _same(
  ExerciseInfo exercise,
  List<SetEntry> sets,
  int times, {
  int? rest,
}) => List.filled(times, [_done(exercise, sets, rest: rest)]);

UsualSets _usual(
  ExerciseInfo exercise,
  List<PastWorkout> history, {
  int usualRest = 120,
  List<WorkoutPlan> plans = const [],
  double kg = 0,
}) => usualSets(
  exercise,
  history: history,
  today: _today,
  usualRest: usualRest,
  plans: plans,
  kg: kg,
);

/// The reps, warm-ups with a `w` and wind-downs with a `d`.
String _reps(ExerciseInfo exercise, List<PastWorkout> history) => [
  for (final set in _usual(exercise, history).sets)
    switch (set.kind) {
      SetKind.warmUp => 'w${set.reps}',
      SetKind.normal => '${set.reps}',
      SetKind.windDown => 'd${set.reps}',
    },
].join(' ');

final _four = _sets([8, 8, 8, 8]);
final _three = _sets([10, 10, 10]);

void main() {
  test('a steady user gets what they always do', () {
    final history = _weekly(_same(_bench, _four, 6, rest: 90));

    final usual = _usual(_bench, history, kg: 60);

    expect(_reps(_bench, history), '8 8 8 8');
    expect(usual.sets.map((set) => set.kg), everyElement(60));
    expect(usual.restSeconds, 90);
  });

  test('one odd day changes nothing', () {
    final history = _weekly([
      [
        _done(_bench, _sets([5, 5])),
      ],
      ..._same(_bench, _three, 6),
    ]);

    expect(_reps(_bench, history), '10 10 10');
  });

  test('a new habit counts from its third time in a row', () {
    List<PastWorkout> after(int times) => _weekly([
      ..._same(_bench, _sets([5, 5, 5, 5, 5]), times),
      ..._same(_bench, _three, 10 - times),
    ]);

    expect(_reps(_bench, after(1)), '10 10 10');
    expect(_reps(_bench, after(2)), '10 10 10');
    expect(_reps(_bench, after(3)), '5 5 5 5 5');
  });

  test('a pyramid is kept set by set', () {
    final history = _weekly([
      [
        _done(_bench, _sets([12, 10, 8])),
      ],
      [
        _done(_bench, _sets([12, 10, 7])),
      ],
      [
        _done(_bench, _sets([12, 10, 8])),
      ],
      [
        _done(_bench, _sets([13, 10, 8])),
      ],
    ]);

    expect(_reps(_bench, history), '12 10 8');
  });

  test('reps that go up are kept, reps about the same become one', () {
    expect(
      _reps(_bench, _weekly(_same(_bench, _sets([6, 8, 10]), 3))),
      '6 8 10',
    );
    expect(
      _reps(_bench, _weekly(_same(_bench, _sets([10, 9, 10]), 3))),
      '10 10 10',
    );
  });

  test('warm-ups and wind-downs are kept where they are usual', () {
    final warm = _sets([8, 8, 8], warmUps: [12, 10], windDowns: [15]);
    final plain = _sets([8, 8, 8]);
    List<PastWorkout> history(List<List<SetEntry>> times) => _weekly([
      for (final sets in times) [_done(_bench, sets)],
    ]);

    expect(
      _reps(_bench, history([warm, warm, plain, warm, warm])),
      'w12 w10 8 8 8 d15',
    );
    expect(_reps(_bench, history([plain, warm, plain, plain])), '8 8 8');
    // Twice is not often enough.
    expect(_reps(_bench, history([warm, warm])), '8 8 8');
    final usual = _usual(_bench, history([warm, warm, warm]), kg: 60);
    expect(usual.sets.map((set) => set.kg), [0, 0, 60, 60, 60, 0]);
  });

  test('what is older than a year no longer counts', () {
    final fives = _same(_bench, _sets([5, 5, 5, 5, 5]), 4);

    expect(_reps(_bench, _weekly(fives, since: 400)), '10 10 10');
    expect(_reps(_bench, _weekly(fives, since: 300)), '5 5 5 5 5');
  });

  test('a new exercise is done as similar ones are', () {
    final history = _weekly([
      for (var i = 0; i < 4; i++)
        [
          _done(_bench, _four, rest: 150),
          _done(_squat, _sets([12, 12, 12])),
        ],
    ]);

    final usual = _usual(_incline, history);

    expect(_reps(_incline, history), '8 8 8 8');
    expect(usual.restSeconds, 150);
  });

  test('the one time of an exercise does not vanish', () {
    final once = [
      [
        _done(_curl, _sets([15, 15])),
      ],
      ..._same(_squat, _four, 6),
    ];

    // Nothing is like it, so the one time speaks.
    expect(_reps(_curl, _weekly(once)), '15 15');
    // Beside similar ones it is one of them.
    final beside = _weekly([
      [
        _done(_incline, _sets([15, 15])),
      ],
      ..._same(_bench, _four, 2),
      [
        _done(_bench, _sets([15, 15])),
      ],
    ]);
    expect(_usual(_incline, beside).sets, hasLength(2));
  });

  test('a new exercise with nothing like it follows the habit', () {
    final fives = _sets([5, 5, 5, 5, 5]);
    List<PastWorkout> history(int workouts) => _weekly([
      for (var i = 0; i < workouts; i++)
        [_done(_bench, fives), _done(_squat, fives)],
    ]);

    expect(_reps(_curl, history(5)), '5 5 5 5 5');
    expect(_reps(_curl, history(4)), '10 10 10');
  });

  test('without a history it is 3 sets of 10 and the usual rest', () {
    final usual = _usual(_bench, const [], usualRest: 90, kg: 40);

    expect(usual.restSeconds, 90);
    expect(
      usual.sets.map((set) => (set.reps, set.kg)),
      List.filled(3, (10, 40)),
    );
  });

  test('a workout in which it was broken off counts half', () {
    List<PastWorkout> history(int? planned) => _weekly([
      for (var i = 0; i < 2; i++)
        [
          _done(_bench, _sets([8]), planned: planned),
        ],
      ..._same(_bench, _three, 3),
    ]);

    expect(_usual(_bench, history(null)).sets, hasLength(1));
    expect(_usual(_bench, history(3)).sets, hasLength(3));
  });

  test('the rest comes from the history, then from the plans', () {
    final plans = [
      WorkoutPlan(
        id: 'push',
        name: 'Push',
        style: CoverStyle.rings,
        color: CoverColor.orange,
        exercises: [
          PlannedExercise(
            id: 'p',
            exercise: _bench,
            sets: _three,
            restSeconds: 100,
          ),
        ],
      ),
    ];
    final known = _weekly(_same(_bench, _three, 3, rest: 180));
    final unknown = _weekly(_same(_bench, _three, 3));

    expect(_usual(_bench, known, plans: plans).restSeconds, 180);
    // On the grid of 15 seconds.
    expect(_usual(_bench, unknown, plans: plans).restSeconds, 105);
    expect(_usual(_bench, unknown, usualRest: 90).restSeconds, 90);
  });

  test('sets stay within 10 and reps within 50', () {
    final history = _weekly(
      _same(_bench, _sets(List.filled(14, 80)), 3, rest: 900),
    );

    final usual = _usual(_bench, history);

    expect(usual.sets.map((set) => set.reps), List.filled(10, 50));
    expect(usual.restSeconds, 600);
  });

  test('cardio takes the usual time and level, else 10 minutes', () {
    List<PastExercise> ride(int minutes, int level) => [
      _done(_bike, [SetEntry.cardio(seconds: minutes * 60, level: level)]),
    ];
    final history = _weekly([ride(45, 9), ride(20, 4), ride(20, 4)]);

    final usual = _usual(_bike, history).sets.single;
    final never = _usual(_bike, const []).sets.single;

    expect((usual.seconds, usual.level), (1200, 4));
    expect((never.seconds, never.level), (600, 0));
    // Lifting says nothing about cardio.
    expect(
      _usual(_bike, _weekly(_same(_bench, _four, 8))).sets.single.seconds,
      600,
    );
  });
}
