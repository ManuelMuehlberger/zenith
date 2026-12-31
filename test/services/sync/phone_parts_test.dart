import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/services/merge/merge_rows.dart';
import 'package:zenith/services/sync/phone_parts.dart';
import 'package:zenith/services/sync/sync_schema.dart';

Rows _rows(Rows some) => {
  for (final table in syncedTables) table: some[table] ?? const [],
};

void main() {
  test('rows become parts, without what is as usual', () {
    final phone = PhoneParts.of(
      _rows({
        'WorkoutTemplate': [
          {'id': 'a', 'name': 'Push', 'folderId': 'f', 'orderIndex': 3},
        ],
        'WorkoutExercise': [
          {
            'id': 'e',
            'workoutTemplateId': 'a',
            'exerciseSlug': 'squat',
            'weightWay': 'last',
            'orderIndex': 0,
          },
        ],
        'WorkoutSet': [
          {
            'id': '2',
            'workoutExerciseId': 'e',
            'setIndex': 1,
            'targetWeight': 60.0,
            'kind': 'normal',
            'isCompleted': 0,
          },
          {'id': '1', 'workoutExerciseId': 'e', 'setIndex': 0},
        ],
      }),
    );
    expect(phone.parts, {
      'plan/a/life': 'true',
      'plan/a/name': '{"name":"Push"}',
      'plan/a/place': '{"folderId":"f"}',
      'entry/e':
          '{"exerciseSlug":"squat","in":"plan/a","sets":[{"id":"1"},'
          '{"id":"2","targetWeight":60}]}',
    });
    expect(phone.orders['plans/f'], ['a']);
    expect(phone.orders['entries/plan/a'], ['e']);
  });

  test('a workout that is not finished is left alone, with all of it', () {
    final phone = PhoneParts.of(
      _rows({
        'Workout': [
          {'id': 'run', 'name': 'a', 'status': 1},
          {'id': 'old', 'name': 'a', 'status': 0},
          {'id': 'done', 'name': 'a', 'status': 2},
        ],
        'WorkoutExercise': [
          for (final id in ['run', 'old', 'done'])
            {'id': 'e-$id', 'workoutId': id, 'exerciseSlug': 'squat'},
        ],
        'WorkoutAchievement': [
          {'id': 'x', 'workoutId': 'run', 'title': 't'},
        ],
      }),
    );
    expect(phone.leftAlone, {'workout/run', 'workout/old'});
    expect(phone.parts.keys, {
      'workout/done/life',
      'workout/done/about',
      'entry/e-done',
    });
    expect(phone.orders.keys, {'folders', 'entries/workout/done'});
  });

  test('rows whose parent is gone are not seen', () {
    final phone = PhoneParts.of(
      _rows({
        'WorkoutExercise': [
          {'id': 'e', 'workoutId': 'gone', 'exerciseSlug': 'squat'},
        ],
        'WorkoutSet': [
          {'id': 's', 'workoutExerciseId': 'gone', 'setIndex': 0},
        ],
        'WorkoutAchievement': [
          {'id': 'x', 'workoutId': 'gone', 'title': 't'},
        ],
      }),
    );
    expect(phone.parts, isEmpty);
  });

  test('own exercises are parts, those of the app only if they are used', () {
    final phone = PhoneParts.of(
      _rows({
        'Exercise': [
          {'slug': 'squat', 'name': 'Squat', 'isCustom': 0},
          {'slug': 'row', 'name': 'Row', 'isCustom': 0},
          {'slug': 'custom-a', 'name': 'Sled', 'isCustom': 1, 'isArchived': 1},
        ],
        'ExerciseSwitch': [
          {
            'id': 7,
            'workoutId': 'w',
            'fromSlug': 'squat',
            'toSlug': 'custom-a',
            'switchedAt': 't',
          },
        ],
      }),
    );
    expect(phone.parts.keys, {
      'exercise/custom-a/life',
      'exercise/custom-a/name',
      'exercise/custom-a/archived',
      'switch/w/t/squat/custom-a',
    });
    expect(phone.bundled.keys, ['bundled/squat']);
  });

  test('the first profile counts, under the same key on every phone', () {
    final phone = PhoneParts.of(
      _rows({
        'UserData': [
          {'id': '1', 'name': 'Alex', 'createdAt': 't', 'units': 'metric'},
          {'id': '2', 'name': 'Kim'},
        ],
      }),
    );
    expect(phone.hasProfile, isTrue);
    expect(jsonDecode(phone.parts['profile/me/name']!), {'name': 'Alex'});
  });

  test('lists are in the order the app shows', () {
    final phone = PhoneParts.of(
      _rows({
        'WorkoutFolder': [
          {'id': 'c', 'name': 'b', 'orderIndex': 1},
          {'id': 'b', 'name': 'A', 'orderIndex': 1},
          {'id': 'a', 'name': 'z', 'orderIndex': null},
        ],
        'WorkoutTemplate': [
          {'id': 'x', 'name': 'b', 'orderIndex': 1},
          {'id': 'y', 'name': 'a', 'orderIndex': 1},
          {'id': 'z', 'name': 'a', 'orderIndex': null},
        ],
      }),
    );
    expect(phone.orders['folders'], ['a', 'b', 'c']);
    expect(phone.orders['plans/'], ['z', 'x', 'y']);
  });

  test('what is not in a list goes to its end, the same on every phone', () {
    expect(arranged(['c', 'a', 'gone'], ['a', 'z', 'c', 'b']), [
      'c',
      'a',
      'b',
      'z',
    ]);
    expect(arranged([], ['b', 'a']), ['a', 'b']);
    expect(idsOf('["a","b"]'), ['a', 'b']);
  });
}
