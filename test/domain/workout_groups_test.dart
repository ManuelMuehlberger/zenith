import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/cover.dart';
import 'package:zenith/domain/history.dart';
import 'package:zenith/domain/workout_groups.dart';

PastWorkout _done(String id, String name, {String? plan, int day = 1}) =>
    PastWorkout(
      id: id,
      planId: plan,
      name: name,
      style: CoverStyle.mosaic,
      color: CoverColor.orange,
      startedAt: DateTime(2026, 1, day),
      minutes: 30,
      exercises: const [],
    );

List<(String, int)> _groups(List<PastWorkout> history) => [
  for (final group in workoutGroups(history)) (group.name, group.times),
];

void main() {
  test('a plan belongs together, also after it was renamed', () {
    final history = [
      _done('b', 'Heavy push', plan: 'p', day: 8),
      _done('a', 'Push day', plan: 'p'),
    ];

    final group = workoutGroups(history).single;

    expect((group.name, group.times), ('Heavy push', 2));
    expect(group.ids, {'a', 'b'});
    expect(group.latest.id, 'b');
  });

  test('a name belongs together, also when the plan was deleted', () {
    expect(
      _groups([
        _done('c', 'Push day', plan: 'new', day: 9),
        _done('b', 'Push day', plan: 'deleted', day: 2),
        _done('a', 'Push day'),
      ]),
      [('Push day', 3)],
    );
  });

  test('a repeat of a workout without a plan joins it, also renamed', () {
    expect(
      _groups([_done('b', 'Legs', plan: 'a', day: 2), _done('a', 'Workout')]),
      [('Legs', 2)],
    );
  });

  test('the most done come first, then the latest', () {
    expect(
      _groups([
        _done('1', 'Run', day: 9),
        _done('2', 'Pull', plan: 'q', day: 8),
        _done('3', 'Push', plan: 'p', day: 3),
        _done('4', 'Push', plan: 'p', day: 2),
        _done('5', 'Swim', day: 1),
      ]),
      [('Push', 2), ('Run', 1), ('Pull', 1), ('Swim', 1)],
    );
  });

  test('has none without a workout', () {
    expect(workoutGroups(const []), isEmpty);
  });

  test('stays quick with years of workouts', () {
    final history = [
      for (var i = 0; i < 3000; i++)
        _done('$i', 'Workout ${i % 7}', plan: 'p${i % 7}'),
    ];
    final watch = Stopwatch()..start();

    final groups = workoutGroups(history);

    expect(groups, hasLength(7));
    expect(watch.elapsed, lessThan(const Duration(seconds: 1)));
  });
}
