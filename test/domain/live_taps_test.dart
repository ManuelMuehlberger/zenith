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
RunningWorkout _workout({
  String current = 'bench',
  int benchLogged = 0,
  bool withRide = false,
  double? lastLogged,
  bool withKinds = false,
}) => RunningWorkout(
  id: 'workout',
  name: 'Push day',
  style: CoverStyle.rings,
  color: CoverColor.steel,
  startedAt: _time(-60),
  lastLoggedAt: lastLogged == null ? null : _time(lastLogged),
  currentExerciseId: current,
  exercises: [
    _exercise('bench', 'Bench press', [
      if (withKinds)
        const SetEntry.strength(reps: 10, kg: 20, kind: SetKind.warmUp),
      const SetEntry.strength(reps: 8, kg: 40),
      const SetEntry.strength(reps: 6, kg: 40),
      if (withKinds)
        const SetEntry.strength(reps: 15, kg: 25, kind: SetKind.windDown),
    ], logged: benchLogged),
    _exercise('row', 'Rowing machine', const [
      SetEntry.cardio(seconds: 600, level: 4),
    ], kind: ExerciseKind.cardio),
    if (withRide)
      _exercise('ride', 'Stationary bike', const [
        SetEntry.cardio(seconds: 300, level: 2),
        SetEntry.cardio(seconds: 300, level: 3),
      ], kind: ExerciseKind.cardio)
    else
      _exercise('push', 'Push-up', const [
        SetEntry.strength(reps: 12, kg: 0),
      ], equipment: Equipment.bodyweight),
  ],
);

DateTime _time(double seconds) =>
    DateTime.fromMillisecondsSinceEpoch(_start + (seconds * 1000).round());

SessionExercise _exercise(
  String id,
  String name,
  List<SetEntry> planned, {
  ExerciseKind kind = ExerciseKind.strength,
  Equipment equipment = Equipment.barbell,
  int logged = 0,
}) => SessionExercise(
  id: id,
  exercise: ExerciseInfo(id: id, name: name, kind: kind, equipment: equipment),
  sets: [
    for (final (index, entry) in planned.indexed)
      SessionSet(
        id: '$id-${index + 1}',
        planned: entry,
        logged: index < logged ? entry : null,
      ),
  ],
  restSeconds: 90,
  takesOverWeight: true,
);

Map<String, Object?> _card(
  RunningWorkout workout, {
  int applied = 4,
  RestTimer? rest,
  CardioClock? clock,
  double? kept,
}) => {
  ...liveCardOf(
    workout,
    unit: WeightUnit.kg,
    restTimer: true,
    clockOf: (id) => id == clock?.exerciseId ? clock : null,
    draftOf: (_) => null,
    rest: rest,
    keptAt: kept == null ? null : _time(kept),
  ).toJson(),
  'applied': applied,
  'vibrate': true,
  'cover': null,
};

RestTimer _rest(double from) =>
    RestTimer(startedAt: _time(from), endsAt: _time(from + 90));

/// The row was started two minutes before.
final _rowing = CardioClock(
  exerciseId: 'row',
  elapsed: const Duration(seconds: 5),
  runningSince: _time(-120),
);

/// Seconds after the start, the button, and the set it shows if that is not the
/// one that is up.
typedef _Tap = (double, LiveAction, String?);

/// The first card, taps on it, and the next card of the app.
typedef _Case = ({
  Map<String, Object?> card,
  List<_Tap> taps,
  Map<String, Object?> next,
});

final _cases = <String, _Case>{
  'a whole workout': (
    card: _card(_workout()),
    taps: [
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
    ],
    // The app has stored the first five and changed nothing.
    next: _card(_workout(), applied: 9),
  ),
  'cardio that runs while other sets are logged': (
    card: _card(_workout(current: 'push'), clock: _rowing),
    taps: [
      (0, LiveAction.log, null),
      (30, LiveAction.log, null),
      (60, LiveAction.log, null),
      (70, LiveAction.pause, null),
      (80, LiveAction.start, null),
      (100, LiveAction.done, null),
    ],
    next: _card(_workout(current: 'push'), clock: _rowing),
  ),
  'a second cardio pauses the first, and each set has its own time': (
    card: _card(_workout(current: 'ride', withRide: true), clock: _rowing),
    taps: [
      (10, LiveAction.start, null),
      (40, LiveAction.done, null),
      (50, LiveAction.start, null),
      (70, LiveAction.done, null),
      (80, LiveAction.log, null),
      (81, LiveAction.log, null),
      (90, LiveAction.start, null),
    ],
    next: _card(_workout(current: 'row', withRide: true), clock: _rowing),
  ),
  'a start that is not stored when the app goes to a strength set': (
    card: _card(_workout(current: 'row')),
    taps: [(0, LiveAction.start, null)],
    next: _card(_workout()),
  ),
  'the question counts from "Keep going", then from the next set': (
    card: _card(_workout(benchLogged: 1, lastLogged: -30), kept: -20),
    taps: [(10, LiveAction.log, null)],
    next: _card(_workout(benchLogged: 2, lastLogged: 10), kept: -20),
  ),
  'a warm-up and a wind-down around the sets': (
    card: _card(_workout(withKinds: true)),
    taps: [
      (0, LiveAction.log, null),
      (10, LiveAction.skip, null),
      (20, LiveAction.log, null),
      (30, LiveAction.log, null),
      (40, LiveAction.log, null),
    ],
    next: _card(_workout(withKinds: true, benchLogged: 4), applied: 9),
  ),
  'a skip that is not stored when the app starts the next rest': (
    card: _card(_workout(), rest: _rest(-30)),
    taps: [(10, LiveAction.skip, null)],
    next: _card(_workout(benchLogged: 1), rest: _rest(20)),
  ),
};

/// When the next card arrives.
const double _later = 400;

Future<Map<String, Object?>> _play(String name, _Case play) async {
  final phone = FakePhone();
  await phone.show(jsonEncode(play.card));

  Map<String, Object?> state(double seconds) => {
    'mode': phone.modeAt(_time(seconds)),
    'step': phone.step['set'],
    'rest': phone.state.rest,
    'clock': phone.state.clock,
    'remind': phone.state.remind,
  };
  Map<String, Object?> tap(_Tap tap) {
    final (seconds, action, set) = tap;
    return {
      'at': _time(seconds).millisecondsSinceEpoch,
      'do': action.name,
      'set': set ?? phone.step['set'],
      'counts': phone.tap(action, _time(seconds), set: set),
      'then': state(seconds),
    };
  }

  final taps = play.taps.map(tap).toList();
  final queue = [...phone.queue];
  await phone.show(jsonEncode(play.next));
  return {
    'name': name,
    'card': play.card,
    'taps': taps,
    'queue': queue,
    'next': {
      'card': play.next,
      'left': [for (final tap in phone.queue) tap['n']],
      'at': _time(_later).millisecondsSinceEpoch,
      'then': state(_later),
    },
  };
}

/// JSON with each card and each tap on a line of its own.
String _lines(Object? value) => switch (value) {
  {'name': _} =>
    '{\n${[for (final MapEntry(:key, :value) in value.entries) '"$key": ${_lines(value)}'].join(',\n')}\n}',
  List<Object?>() => '[\n${value.map(_lines).join(',\n')}\n]',
  _ => jsonEncode(value),
};

/// Taps on the phone and what each one leads to. The tests of the native code
/// read the same file, so that all three agree. After a change on purpose write
/// it again with `flutter test --update-goldens test/domain/live_taps_test.dart`
/// and run those tests as well.
void main() {
  test('every phone counts taps the same way', () async {
    final all = [
      for (final MapEntry(:key, :value) in _cases.entries)
        await _play(key, value),
    ];

    final file = File(_path);
    if (autoUpdateGoldenFiles) file.writeAsStringSync('${_lines(all)}\n');

    expect(jsonDecode(jsonEncode(all)), jsonDecode(file.readAsStringSync()));
  });
}
