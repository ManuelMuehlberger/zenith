import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/cover.dart';
import 'package:zenith/domain/exercise.dart';
import 'package:zenith/domain/live_card.dart';
import 'package:zenith/domain/plan.dart';
import 'package:zenith/domain/profile.dart';
import 'package:zenith/domain/session.dart';

final _time = DateTime(2026, 6, 1, 18);

SessionExercise _exercise(
  String id,
  List<SetEntry> planned, {
  int logged = 0,
  ExerciseKind kind = ExerciseKind.strength,
  Equipment equipment = Equipment.barbell,
  bool takesOverWeight = true,
  bool logsLevel = true,
}) => SessionExercise(
  id: id,
  exercise: ExerciseInfo(
    id: id,
    name: 'The $id',
    kind: kind,
    equipment: equipment,
    logsLevel: logsLevel,
  ),
  sets: [
    for (final (index, entry) in planned.indexed)
      SessionSet(
        id: '$id-${index + 1}',
        planned: entry,
        logged: index < logged ? entry : null,
      ),
  ],
  restSeconds: 90,
  takesOverWeight: takesOverWeight,
);

const _bench = SetEntry.strength(reps: 8, kg: 40);
const _tenMinutes = SetEntry.cardio(seconds: 600, level: 0);

LiveCard _card(
  List<SessionExercise> exercises, {
  String? current,
  WeightUnit unit = WeightUnit.kg,
  bool restTimer = true,
  RestTimer? rest,
  CardioClock? clock,
  Map<String, SetEntry> drafts = const {},
}) => liveCardOf(
  RunningWorkout(
    id: 'w',
    name: 'Push day',
    style: CoverStyle.rings,
    color: CoverColor.steel,
    startedAt: _time,
    exercises: exercises,
    currentExerciseId: current ?? exercises.firstOrNull?.id,
  ),
  unit: unit,
  restTimer: restTimer,
  rest: rest,
  clockOf: (id) => clock?.exerciseId == id ? clock : null,
  draftOf: (set) => drafts[set.id],
);

List<String> _labels(LiveFace face) => [
  for (final button in face.buttons) button.label,
];

void main() {
  group('a set', () {
    test('says what is up', () {
      final step = _card([
        _exercise('bench', List.filled(3, _bench), logged: 1),
      ]).steps.first;
      final face = step.faces[LiveMode.work]!;

      expect(
        (step.title, step.setId, step.setsDone),
        ('The bench', 'bench-2', 1),
      );
      expect(
        (face.line, face.big, face.right),
        ('Set 2 of 3', '40 kg × 8', null),
      );
      expect(face.buttons, [
        (action: LiveAction.log, label: 'Log set 2', look: LiveLook.main),
      ]);
      expect((face.lead, face.short, face.dot), ('Set 2', '40 kg', '2'));
      expect(face.text, 'Set 2 of 3');
      expect(face.chip, 'Set 2');
    });

    test('that follows a rest says so', () {
      final face = _card([
        _exercise('bench', List.filled(3, _bench), logged: 1),
      ]).steps.first.faces[LiveMode.over]!;

      expect((face.line, face.right), ('Set 2 of 3', 'Rest is over'));
      expect((face.short, face.dot, face.chip), ('Go', 'Go', 'Go'));
      expect(face.text, 'Rest is over, set 2 of 3');
      expect(_labels(face), ['Log set 2']);
    });

    test('without a weight shows the reps', () {
      const bare = SetEntry.strength(reps: 8, kg: 0);
      final step = _card([
        _exercise('push-up', [bare], equipment: Equipment.bodyweight),
      ]).steps.first;
      final face = step.faces[LiveMode.work]!;

      expect((face.big, face.short), ('8 reps', '8 reps'));
      expect(step.alert, 'The push-up, set 1 of 1, 8 reps');
    });

    test('of a barbell without a weight starts with the empty bar', () {
      const bare = SetEntry.strength(reps: 8, kg: 0);
      final steps = _card([
        _exercise('bench', [bare, bare], takesOverWeight: false),
      ]).steps;

      expect(steps.first.faces[LiveMode.work]!.big, '20 kg × 8');
      expect(steps.take(2).map((step) => step.entry.kg), [20, 20]);
    });

    test('in lb is rounded to what can be loaded', () {
      final step = _card([
        _exercise('bench', [const SetEntry.strength(reps: 8, kg: 60)]),
      ], unit: WeightUnit.lb).steps.first;

      expect(step.faces[LiveMode.work]!.big, '132.5 lb × 8');
      // What is logged stays in kg.
      expect(step.entry.kg, 60);
    });
  });

  group('a rest', () {
    test('shows the next set and both buttons', () {
      final step = _card([
        _exercise('bench', List.filled(3, _bench), logged: 1),
      ]).steps.first;
      final face = step.faces[LiveMode.rest]!;

      expect(
        (face.goal, face.right, face.big),
        ('40 kg × 8', 'Set 2 of 3', null),
      );
      expect(face.buttons, [
        (action: LiveAction.extend, label: '+30 s', look: LiveLook.quiet),
        (action: LiveAction.skip, label: 'Skip', look: LiveLook.light),
      ]);
      expect(face.hasBar, isTrue);
      expect((face.lead, face.short, face.dot), ('Set 2', null, null));
      expect((face.text, face.chip), ('Then set 2 of 3, 40 kg × 8', null));
      expect(step.alert, 'The bench, set 2 of 3, 40 kg × 8');
    });

    test('before another exercise says that', () {
      final card = _card([
        _exercise('bench', [_bench, _bench], logged: 1),
        _exercise('squat', [_bench]),
      ]);
      final [bench, squat, _] = card.steps;

      expect(bench.faces[LiveMode.rest]!.right, 'Set 2 of 2');
      expect(squat.faces[LiveMode.rest]!.right, 'Next exercise');
      expect(squat.faces[LiveMode.rest]!.text, 'Next exercise, 40 kg × 8');
    });

    test('follows every set but the last, and none without the timer', () {
      final exercises = [
        _exercise('bench', [_bench, _bench]),
        _exercise('squat', [_bench]),
      ];

      expect(
        [for (final step in _card(exercises).steps) step.restSeconds],
        [90, 90, 0, 0],
      );
      expect(
        [
          for (final step in _card(exercises, restTimer: false).steps)
            step.restSeconds,
        ],
        [0, 0, 0, 0],
      );
    });
  });

  group('the steps', () {
    test('are the open sets, from the current exercise on', () {
      final card = _card([
        _exercise('a', [_bench, _bench], logged: 1),
        _exercise('b', [_bench, _bench]),
        _exercise('c', [_bench], logged: 1),
        _exercise('d', [_bench]),
      ], current: 'b');

      expect(
        [for (final step in card.steps) step.setId],
        ['b-1', 'b-2', 'd-1', 'a-2', ''],
      );
      expect([for (final step in card.steps) step.setsDone], [2, 3, 4, 5, 6]);
      expect(card.sets, [2, 2, 1, 1]);
      expect(card.steps.last.kind, LiveKind.done);
    });

    test('take over the weight like the app does', () {
      const ramp = [
        SetEntry.strength(reps: 10, kg: 40),
        SetEntry.strength(reps: 8, kg: 50),
      ];
      const drafts = {
        'a-1': SetEntry.strength(reps: 9, kg: 45),
        'a-2': SetEntry.strength(reps: 1, kg: 1),
      };

      List<(int, double)> entries({required bool takesOver}) => [
        for (final step in _card([
          _exercise('a', ramp, takesOverWeight: takesOver),
        ], drafts: drafts).steps.take(2))
          (step.entry.reps, step.entry.kg),
      ];

      expect(entries(takesOver: true), [(9, 45), (8, 45)]);
      expect(entries(takesOver: false), [(9, 45), (8, 50)]);
    });

    test('end with finishing', () {
      final done = _card([
        _exercise('a', [_bench], logged: 1),
      ]).steps.single;
      final face = done.faces[LiveMode.work]!;

      expect((done.kind, done.title), (LiveKind.done, 'Push day'));
      expect((face.line, face.right), ('All sets done', null));
      expect((face.lead, face.short, face.chip), ('Done', null, 'Done'));
      expect(face.buttons.single.action, LiveAction.finish);
      expect(_labels(face), ['Finish workout']);
    });

    test('of a workout without exercises ask for one', () {
      final empty = _card([]).steps.single;
      final face = empty.faces[LiveMode.work]!;

      expect((empty.kind, empty.title), (LiveKind.empty, 'No exercises yet'));
      expect(face.buttons.single.action, LiveAction.add);
      expect(_labels(face), ['Add exercise']);
    });
  });

  group('cardio', () {
    LiveStep step([SetEntry entry = _tenMinutes, CardioClock? clock]) => _card([
      _exercise('row', [entry], kind: ExerciseKind.cardio),
    ], clock: clock).steps.first;

    test('counts up to its goal', () {
      final faces = step().faces;

      expect(faces[LiveMode.work]!.line, 'Goal 10 min');
      expect(_labels(faces[LiveMode.work]!), ['Start']);
      expect(_labels(faces[LiveMode.run]!), ['Pause', 'Done']);
      expect(faces[LiveMode.run]!.hasBar, isTrue);
      expect(faces[LiveMode.pause]!.line, 'Paused, goal 10 min');
      expect(_labels(faces[LiveMode.pause]!), ['Start', 'Done']);
      expect(faces[LiveMode.over]!.text, 'Rest is over, goal 10 min');
      expect(faces[LiveMode.over]!.line, 'Goal 10 min');
      expect(faces[LiveMode.rest]!.goal, '10 min');
      expect(faces[LiveMode.run]!.beside, 'of 10 min');
      expect(faces[LiveMode.pause]!.beside, 'of 10 min');
      expect(faces[LiveMode.work]!.beside, isNull);
      for (final MapEntry(key: mode, value: face) in faces.entries) {
        expect(face.lead, mode == LiveMode.pause ? 'Paused' : 'Cardio');
        expect(face.big, isNull);
      }
    });

    test('without a goal has no bar', () {
      final faces = step(const SetEntry.cardio(seconds: 0, level: 0)).faces;

      expect(faces[LiveMode.work]!.line, 'Cardio');
      expect(faces[LiveMode.pause]!.line, 'Paused');
      expect(faces[LiveMode.run]!.hasBar, isFalse);
      expect(faces[LiveMode.run]!.beside, isNull);
    });

    test('is logged with the level the app would log', () {
      expect(step().entry.level, 5);
      final plain = _card([
        _exercise(
          'row',
          [const SetEntry.cardio(seconds: 600, level: 3)],
          kind: ExerciseKind.cardio,
          logsLevel: false,
        ),
      ]).steps.first;
      expect(plain.entry.level, 0);
    });

    test('has its clock on the set that is logged next', () {
      const clock = CardioClock(
        exerciseId: 'row',
        elapsed: Duration(seconds: 65),
      );
      final steps = _card([
        _exercise('row', [_tenMinutes, _tenMinutes], kind: ExerciseKind.cardio),
      ], clock: clock).steps;

      expect([for (final step in steps) step.clock], [clock, null, null]);
    });
  });

  test('a clock runs on while another exercise is up, a rest ends', () {
    final rest = RestTimer(
      startedAt: _time,
      endsAt: _time.add(const Duration(seconds: 90)),
    );
    final clock = CardioClock(
      exerciseId: 'row',
      elapsed: const Duration(seconds: 5),
      runningSince: _time,
    );
    final row = _exercise('row', [_tenMinutes], kind: ExerciseKind.cardio);
    final bench = _exercise('bench', [_bench]);
    final from = _time.millisecondsSinceEpoch;

    final lifting = _card([bench, row], clock: clock, rest: rest).toJson();
    expect(
      [
        for (final step in lifting['steps']! as List)
          (step as Map<String, Object?>)['clock'],
      ],
      [
        null,
        [5000, from],
        null,
      ],
    );
    expect(lifting['rest'], [from, from + 90000]);
    final done = _card([
      _exercise('a', [_bench], logged: 1),
    ], rest: rest);
    expect(done.rest, isNull);
  });

  test('brings the notification for a workout that was left open', () {
    final card = _card([
      _exercise('bench', [_bench]),
    ]);

    final remind = card.toJson()['remind']! as Map;

    expect(remind['title'], 'Push day is still running');
    expect(remind['last'], isNull);
  });

  group('a tap', () {
    const json = {
      'n': 3,
      'workout': 'w',
      'do': 'log',
      'exercise': 'bench',
      'set': 'bench-1',
      'reps': 8,
      'kg': 40,
      'seconds': 0,
      'level': 0,
      'at': 1000,
      'rest': [1000, 91000],
      'clock': null,
    };

    test('is read with everything it changed', () {
      final tap = LiveTap.fromJson(json);

      expect((tap.number, tap.workoutId, tap.setId), (3, 'w', 'bench-1'));
      expect(tap.isLog, isTrue);
      expect((tap.entry.reps, tap.entry.kg), (8, 40));
      expect(tap.at.millisecondsSinceEpoch, 1000);
      expect(tap.rest!.endsAt.millisecondsSinceEpoch, 91000);
      expect(tap.clock, isNull);
    });

    test('of a clock belongs to its exercise', () {
      final tap = LiveTap.fromJson({
        ...json,
        'do': 'start',
        'rest': null,
        'clock': [500, 1000],
      });

      expect((tap.isLog, tap.rest), (false, null));
      expect(tap.clock!.exerciseId, 'bench');
      expect(tap.clock!.elapsed.inMilliseconds, 500);
      expect(tap.clock!.runningSince!.millisecondsSinceEpoch, 1000);
    });

    test('that makes no sense is refused', () {
      for (final key in ['n', 'workout', 'do', 'exercise', 'set', 'at']) {
        expect(
          () => LiveTap.fromJson({...json, key: null}),
          throwsA(isA<TypeError>()),
          reason: key,
        );
      }
      expect(() => LiveTap.fromJson({...json, 'do': 'x'}), throwsArgumentError);
    });
  });

  group('warm-up and wind-down', () {
    const warmUp = SetEntry.strength(reps: 10, kg: 20, kind: SetKind.warmUp);
    const windDown = SetEntry.strength(
      reps: 12,
      kg: 30,
      kind: SetKind.windDown,
    );
    final exercise = _exercise('bench', [warmUp, _bench, _bench, windDown]);

    test('are named, and only normal sets are numbered', () {
      final steps = _card([exercise]).steps;
      final faces = [
        for (final step in steps.take(4)) step.faces[LiveMode.work]!,
      ];

      expect(
        [for (final face in faces) face.line],
        ['Warm-up', 'Set 1 of 2', 'Set 2 of 2', 'Wind-down'],
      );
      expect(
        [for (final face in faces) face.buttons.single.label],
        ['Log warm-up', 'Log set 1', 'Log set 2', 'Log wind-down'],
      );
      expect(
        [for (final face in faces) face.dot],
        ['\u2197', '1', '2', '\u2198'],
      );
      expect(faces.first.lead, 'Warm-up');
      expect(steps.first.alert, 'The bench, warm-up, 20 kg \u00d7 10');
    });

    test('pass no weight on', () {
      final steps = _card([exercise]).steps;

      expect(steps.take(4).map((step) => step.entry.kg), [20, 40, 40, 30]);
    });
  });

  test('a set changed ahead takes no weight of the set before it', () {
    const open = SetEntry.strength(reps: 8, kg: 60);
    const own = SetEntry.strength(reps: 5, kg: 40);
    final card = liveCardOf(
      RunningWorkout(
        id: 'w',
        name: 'Push day',
        style: CoverStyle.rings,
        color: CoverColor.steel,
        startedAt: DateTime(2026, 6, 1),
        currentExerciseId: 'e',
        exercises: const [
          SessionExercise(
            id: 'e',
            exercise: ExerciseInfo(
              id: 'bench',
              name: 'Bench',
              kind: ExerciseKind.strength,
              equipment: Equipment.barbell,
            ),
            restSeconds: 90,
            takesOverWeight: true,
            sets: [
              SessionSet(id: '1', planned: open),
              SessionSet(id: '2', planned: own, hasOwnWeight: true),
              SessionSet(id: '3', planned: open),
            ],
          ),
        ],
      ),
      unit: WeightUnit.kg,
      restTimer: true,
      clockOf: (_) => null,
      draftOf: (set) =>
          set.id == '1' ? const SetEntry.strength(reps: 8, kg: 70) : null,
    );

    // The third one follows the changed one, which passes its weight on.
    expect(
      [for (final step in card.steps.take(3)) step.entry.kg],
      [70, 40, 40],
    );
  });
}
