import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/cover.dart';
import 'package:zenith/domain/exercise.dart';
import 'package:zenith/domain/live_card.dart';
import 'package:zenith/domain/plan.dart';
import 'package:zenith/domain/profile.dart';
import 'package:zenith/domain/session.dart';

import '../helpers/fake_phone.dart';

const _path = 'test/fixtures/live_taps.json';
const _start = 1780000000000;

/// Bench press, rowing and push-ups: every kind of step.
final _workout = RunningWorkout(
  id: 'workout',
  name: 'Push day',
  style: CoverStyle.rings,
  color: CoverColor.steel,
  startedAt: DateTime.fromMillisecondsSinceEpoch(_start - 60000),
  currentExerciseId: 'bench',
  exercises: [
    _exercise('bench', 'Bench press', const [
      SetEntry.strength(reps: 8, kg: 40),
      SetEntry.strength(reps: 6, kg: 40),
    ]),
    _exercise('row', 'Rowing machine', const [
      SetEntry.cardio(seconds: 600, level: 4),
    ], kind: ExerciseKind.cardio),
    _exercise('push', 'Push-up', const [SetEntry.strength(reps: 12, kg: 0)]),
  ],
);

SessionExercise _exercise(
  String id,
  String name,
  List<SetEntry> planned, {
  ExerciseKind kind = ExerciseKind.strength,
}) => SessionExercise(
  id: id,
  exercise: ExerciseInfo(
    id: id,
    name: name,
    kind: kind,
    equipment: Equipment.barbell,
  ),
  sets: [
    for (final (index, entry) in planned.indexed)
      SessionSet(id: '$id-${index + 1}', planned: entry),
  ],
  restSeconds: 90,
  takesOverWeight: true,
);

/// Seconds after the start, the button, and the set it shows if that is not the
/// one that is up.
const _taps = <(double, LiveAction, String?)>[
  (0, LiveAction.log, null),
  // A double tap, which would land on "Skip".
  (0.2, LiveAction.skip, null),
  // Drawn before the first tap.
  (1, LiveAction.log, 'bench-1'),
  (10, LiveAction.extend, null),
  (10.1, LiveAction.extend, null),
  (20, LiveAction.skip, null),
  (30, LiveAction.log, null),
  // After the end it counts from now.
  (200, LiveAction.extend, null),
  (210, LiveAction.start, null),
  (275.5, LiveAction.pause, null),
  (300, LiveAction.start, null),
  (310, LiveAction.done, null),
  (320, LiveAction.log, null),
  (330, LiveAction.log, null),
];

/// Taps on the phone and what each one leads to. The tests of the native code
/// read the same file, so that all three agree. After a change on purpose write
/// it again with `flutter test --update-goldens test/domain/live_taps_test.dart`
/// and run those tests as well.
void main() {
  test('every phone counts taps the same way', () async {
    final card = {
      ...liveCardOf(
        _workout,
        unit: WeightUnit.kg,
        restTimer: true,
        clockOf: (_) => null,
        draftOf: (_) => null,
      ).toJson(),
      'applied': 4,
      'vibrate': true,
      'cover': null,
    };
    final phone = FakePhone();
    await phone.show(jsonEncode(card));

    Map<String, Object?> state(int at) => {
      'mode': phone.modeAt(DateTime.fromMillisecondsSinceEpoch(at)),
      'step': phone.step['set'],
      'rest': phone.state.rest,
      'clock': phone.state.clock,
    };
    final taps = [
      for (final (seconds, action, set) in _taps)
        {
          'at': _start + (seconds * 1000).round(),
          'do': action.name,
          'set': set ?? phone.step['set'],
          'counts': phone.tap(
            action,
            DateTime.fromMillisecondsSinceEpoch(
              _start + (seconds * 1000).round(),
            ),
            set: set,
          ),
          'then': state(_start + (seconds * 1000).round()),
        },
    ];
    final queue = [...phone.queue];
    // The app has stored the first five and changed nothing.
    await phone.show(jsonEncode({...card, 'applied': 9}));
    final all = {
      'card': card,
      'taps': taps,
      'queue': queue,
      'left': [for (final tap in phone.queue) tap['n']],
    };

    final file = File(_path);
    const encoder = JsonEncoder.withIndent('  ');
    if (autoUpdateGoldenFiles) {
      file.writeAsStringSync('${encoder.convert(all)}\n');
    }

    expect(jsonDecode(jsonEncode(all)), jsonDecode(file.readAsStringSync()));
  });
}
