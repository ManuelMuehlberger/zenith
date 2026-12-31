import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/services/merge/merge_rows.dart';
import 'package:zenith/services/sync/part.dart';
import 'package:zenith/services/sync/part_key.dart';
import 'package:zenith/services/sync/phone_parts.dart';
import 'package:zenith/services/sync/show_target.dart';
import 'package:zenith/services/sync/sync_schema.dart';

const _stamp = '0mjuoqi33-0000-aaaaaaaaaaaaaaaa';

ShowTarget _target(
  Map<String, String?> values, [
  PhoneParts? phone,
]) => ShowTarget({
  for (final MapEntry(:key, :value) in values.entries) key: Part(_stamp, value),
}, phone ?? PhoneParts.of({for (final table in syncedTables) table: const []}));

void main() {
  test('parts of what is gone, or never came, are not shown', () {
    final target = _target({
      'plan/p/life': null,
      'plan/p/name': '{"name":"P"}',
      'plan/q/name': '{"name":"Q"}',
      'workout/w/life': 'true',
      'entry/1': '{"exerciseSlug":"squat","in":"workout/w","sets":[]}',
      'entry/2': '{"exerciseSlug":"squat","in":"plan/p","sets":[]}',
      'entry/3': '{"exerciseSlug":"squat","in":"plan/new","sets":[]}',
    });
    expect(target.parts.keys, {'workout/w/life', 'entry/1'});
    expect(target.orders, {
      'entries/workout/w': ['1'],
    });
  });

  test('a list is in the order of the book, and what is new comes last', () {
    final target = _target({
      for (final id in ['a', 'b', 'c', 'd']) 'plan/$id/life': 'true',
      'plan/d/place': '{"folderId":"f"}',
      'folder/f': '{"name":"F"}',
      'order/plans/': '["c","gone","a"]',
    });
    expect(target.orders, {
      'folders': ['f'],
      plansList(null): ['c', 'a', 'b'],
      plansList('f'): ['d'],
    });
  });

  test('a set with the id of a running workout gets another one', () {
    final phone = PhoneParts.of({
      for (final table in syncedTables) table: const [],
      'Workout': [
        {'id': 'run', 'status': 1},
      ],
      'WorkoutExercise': [
        {'id': 'e', 'workoutId': 'run', 'exerciseSlug': 'squat'},
      ],
      'WorkoutSet': [
        {'id': 's', 'workoutExerciseId': 'e'},
      ],
    });
    final target = _target({
      'workout/w/life': 'true',
      'workout/run/life': 'true',
      'entry/1':
          '{"exerciseSlug":"squat","in":"workout/w","sets":[{"id":"s"}]}',
    }, phone);
    expect(target.isAlive('workout/run'), isFalse);
    expect(target.parts['entry/1'], contains(otherId('s')));
  });
}
