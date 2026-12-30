import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/services/dao/cover_assignment.dart';
import 'package:zenith/services/merge/merge_plan.dart';
import 'package:zenith/services/merge/merge_rows.dart';

import 'merge_fixtures.dart';

MergePlan _plan(Data phone, Data backup) =>
    planMerge(phone: phone.rows, backup: backup.rows);

/// The ready-made "Lower body" as the app writes it in the first place.
void _readyMade(Data data, String id, {double kg = 0}) {
  final cover = CoverAssignment.rotation(0);
  data.add('WorkoutTemplate', {
    'id': id,
    'name': 'Lower body',
    'orderIndex': 0,
    'coverStyle': cover.style,
    'coverColor': cover.color,
  });
  for (final (index, (slug, sets, reps)) in const [
    ('squat', 4, 8),
    ('romanian-deadlift', 3, 10),
    ('leg-press', 3, 12),
    ('lying-leg-curl', 3, 12),
    ('standing-calf-raise', 4, 12),
  ].indexed) {
    data.add('WorkoutExercise', {
      'id': '$id-$index',
      'workoutTemplateId': id,
      'exerciseSlug': slug,
      'orderIndex': index,
      'weightWay': 'last',
    });
    for (var set = 0; set < sets; set++) {
      data.add('WorkoutSet', {
        'id': '$id-$index-$set',
        'workoutExerciseId': '$id-$index',
        'setIndex': set,
        'targetReps': reps,
        'targetWeight': kg,
        'targetRestSeconds': 120,
        'isCompleted': 0,
        'kind': 'normal',
      });
    }
  }
}

void main() {
  group('workouts', () {
    test('of both stay as on the phone, whatever the backup says', () {
      final phone = Data()..workout('w', kg: 60, notes: 'phone');
      final backup = Data()..workout('w', kg: 80, notes: 'backup');
      final plan = _plan(phone, backup);

      expect(plan.isEmpty, isTrue);
      expect(plan.contents.inBoth, 1);
      expect(plan.contents.changed, 1);
      expect(plan.contents.hasNothingNew, isTrue);
      expect(_plan(phone, phone).contents.changed, 0);
    });

    test('only in the backup come with every row as it is', () {
      final backup = Data()
        ..workout('w', slugs: ['squat', 'bench-press'], notes: 'hard')
        ..award('a', 'w')
        ..switched(7, 'w', 'squat', 'bench-press');
      final plan = _plan(Data()..workout('other'), backup);

      for (final table in [
        'Workout',
        'WorkoutExercise',
        'WorkoutSet',
        'WorkoutAchievement',
        'ExerciseSwitch',
      ]) {
        // Without a folder there is nothing to follow.
        expect(
          [
            for (final row in byId(plan.added, table).values)
              {...row}..remove('folderId'),
          ],
          backup[table],
          reason: table,
        );
      }
      expect(plan.contents.onlyInBackup, 1);
      expect(plan.contents.onlyOnPhone, 1);
      expect(plan.contents.lastWorkout, DateTime(2026, 3, 4, 18));
    });

    test('that run or are none stay in the backup', () {
      final backup = Data()
        ..workout('running', status: 1)
        ..workout('none', status: 0);
      expect(_plan(Data(), backup).isEmpty, isTrue);
    });

    test('that run on the phone stay when the backup finished them', () {
      final plan = _plan(Data()..workout('w', status: 1), Data()..workout('w'));
      expect(plan.isEmpty, isTrue);
      expect(plan.contents.onlyOnPhone, 0);
    });

    test('get new ids for taken rows, and what belongs to them follows', () {
      final phone = Data()..workout('p');
      final backup = Data()
        ..workout('b')
        ..award('a', 'b')
        ..switched(1, 'b', 'squat', 'bench-press')
        ..switched(2, 'b', 'bench-press', 'squat');
      backup['WorkoutExercise'].single['id'] = 'p-e0';
      for (final set in backup['WorkoutSet']) {
        set['workoutExerciseId'] = 'p-e0';
      }
      backup['WorkoutSet'].first['id'] = 'p-e0-s0';
      phone
        ..award('a', 'p')
        ..switched(2, 'p', 'squat', 'bench-press');

      final added = _plan(phone, backup).added;

      final exercise = byId(added, 'WorkoutExercise').values.single;
      expect(exercise['id'], otherId('p-e0'));
      expect(exercise['workoutId'], 'b');
      final sets = byId(added, 'WorkoutSet');
      expect(sets.keys, [otherId('p-e0-s0'), 'b-e0-s1']);
      expect(
        {for (final set in sets.values) set['workoutExerciseId']},
        {exercise['id']},
      );
      expect(byId(added, 'WorkoutAchievement').keys, [otherId('a')]);
      // They keep their order.
      expect(
        [
          for (final row in byId(added, 'ExerciseSwitch').values)
            row['fromSlug'],
        ],
        ['squat', 'bench-press'],
      );
      expect(byId(added, 'ExerciseSwitch').keys, [3, 4]);
    });

    test('never take in rows that a lost workout left on the phone', () {
      final phone = Data()..workout('w');
      phone['Workout'].clear();
      final backup = Data()..workout('w');

      final added = _plan(phone, backup).added;

      expect(byId(added, 'Workout').keys, [otherId('w')]);
      expect(byId(added, 'WorkoutExercise').keys, [otherId('w-e0')]);
      phone.add('Workout', byId(added, 'Workout').values.single);
      expect(_plan(phone, backup).added, isEmpty);
    });

    test('bring no switch that the phone still has', () {
      final backup = Data()
        ..workout('w')
        ..switched(5, 'w', 'squat', 'bench-press');
      final phone = Data()..switched(1, 'w', 'squat', 'bench-press');
      expect(byId(_plan(phone, backup).added, 'ExerciseSwitch'), isEmpty);
    });
  });

  group('plans', () {
    test('of both stay as on the phone', () {
      final plan = _plan(
        Data()..plan('p', 'Push', kg: 60),
        Data()..plan('p', 'Push it', kg: 80, slugs: ['squat']),
      );
      expect(plan.isEmpty, isTrue);
    });

    test('with the same name and exercises are one', () {
      final phone = Data()..plan('p', 'Push', slugs: ['a', 'b']);
      final backup = Data()
        ..plan('b', ' push ', slugs: ['a', 'b'], kg: 100)
        ..workout('w', plan: 'b');
      final plan = _plan(phone, backup);

      expect(plan.contents.plans, isEmpty);
      expect(byId(plan.added, 'WorkoutTemplate'), isEmpty);
      expect(byId(plan.added, 'Workout')['w']!['templateId'], 'p');
    });

    test('with the same own exercises under another slug are one', () {
      final phone = Data()
        ..exercise('custom-sled-2', 'Sled')
        ..plan('p', 'Push', slugs: ['custom-sled-2']);
      final backup = Data()
        ..exercise('custom-sled', 'Sled')
        ..plan('b', 'Push', slugs: ['custom-sled']);
      expect(_plan(phone, backup).isEmpty, isTrue);
    });

    test('with the same name and other exercises stay both', () {
      final phone = Data()..plan('p', 'Push', slugs: ['a', 'b']);
      for (final slugs in [
        ['b', 'a'],
        ['a'],
        <String>[],
      ]) {
        final plan = _plan(phone, Data()..plan('b', 'Push', slugs: slugs));
        expect(plan.contents.plans, ['Push']);
        expect(plan.madeWay, isEmpty);
      }
    });

    test('go to the end of their folder in their order', () {
      final phone = Data()
        ..folder('f', 'Gym')
        ..plan('p0', 'Zero')
        ..plan('p1', 'One', place: 6)
        ..plan('p2', 'Two', folder: 'f', place: 1);
      final backup = Data()
        ..folder('other', ' GYM')
        ..plan('b1', 'Late', place: 3)
        ..plan('b0', 'Early', place: 1)
        ..plan('b2', 'In the gym', folder: 'other');
      final added = byId(_plan(phone, backup).added, 'WorkoutTemplate');

      expect(
        {
          for (final row in added.values)
            row['name']: (row['folderId'], row['orderIndex']),
        },
        {'Early': (null, 7), 'Late': (null, 8), 'In the gym': ('f', 2)},
      );
    });

    test('bring their folder if the phone has none of that name', () {
      final backup = Data()
        ..folder('f', 'Travel', place: 4)
        ..folder('empty', 'Empty')
        ..plan('b', 'Hotel', folder: 'f')
        ..workout('w', plan: 'b');
      backup['Workout'].single['folderId'] = 'f';
      final phone = Data()..folder('g', 'Gym', place: 2);
      final added = _plan(phone, backup).added;

      expect(byId(added, 'WorkoutFolder').keys, ['f']);
      expect(byId(added, 'WorkoutFolder')['f']!['orderIndex'], 3);
      expect(byId(added, 'WorkoutTemplate')['b']!['folderId'], 'f');
      expect(byId(added, 'Workout')['w']!['folderId'], 'f');
    });

    test('of a folder that is missing go into none', () {
      final backup = Data()
        ..plan('b', 'Push', folder: 'gone')
        ..workout('w');
      backup['Workout'].single['folderId'] = 'gone';
      final added = _plan(Data()..folder('g', 'Gym'), backup).added;
      expect(byId(added, 'WorkoutTemplate')['b']!['folderId'], isNull);
      expect(byId(added, 'Workout')['w']!['folderId'], isNull);
    });

    test('of a deleted plan come back to the workouts of the phone', () {
      final phone = Data()..workout('w', plan: 'b');
      final plan = _plan(phone, Data()..plan('b', 'Push'));
      expect(byId(plan.added, 'WorkoutTemplate').keys, ['b']);
      expect(plan.earlier, {(table: 'Workout', id: 'w')});
    });
  });

  group('a ready-made plan', () {
    test('makes way for the one of the person', () {
      final phone = Data();
      _readyMade(phone, 'r');
      final backup = Data()
        ..plan('b', 'Lower body', slugs: ['squat'])
        ..workout('w', plan: 'b');
      final plan = _plan(phone, backup);

      expect(plan.madeWay, {'r'});
      expect(byId(plan.added, 'WorkoutTemplate').keys, ['b']);
      expect(byId(plan.added, 'Workout')['w']!['templateId'], 'b');
    });

    test('also for one with the same exercises and own weights', () {
      final phone = Data();
      _readyMade(phone, 'r');
      final backup = Data();
      _readyMade(backup, 'b', kg: 80);
      expect(_plan(phone, backup).madeWay, {'r'});
    });

    test('stays for one that says the same', () {
      final phone = Data();
      _readyMade(phone, 'r');
      final backup = Data()..workout('w', plan: 'b');
      _readyMade(backup, 'b');
      final plan = _plan(phone, backup);
      expect(plan.madeWay, isEmpty);
      expect(byId(plan.added, 'WorkoutTemplate'), isEmpty);
      expect(byId(plan.added, 'Workout')['w']!['templateId'], 'r');
    });

    test('stays beside the other once it was used or changed', () {
      for (final change in <void Function(Data)>[
        (data) => data.workout('used', plan: 'r', status: 1),
        (data) => data['WorkoutSet'].first['targetWeight'] = 20.0,
        (data) => data['WorkoutTemplate'].single['coverStyle'] = 'braid',
      ]) {
        final phone = Data();
        _readyMade(phone, 'r');
        change(phone);
        final plan = _plan(
          phone,
          Data()..plan('b', 'Lower body', slugs: ['squat']),
        );
        expect(plan.madeWay, isEmpty);
        expect(plan.contents.plans, ['Lower body']);
      }
    });

    test('makes way once', () {
      final phone = Data();
      _readyMade(phone, 'r');
      final plan = _plan(
        phone,
        Data()
          ..plan('b', 'Lower body', slugs: ['squat'])
          ..plan('c', 'Lower body', slugs: ['deadlift']),
      );
      expect(plan.madeWay, {'r'});
      expect(plan.contents.plans, hasLength(2));
    });
  });

  test('own exercises follow into workouts, plans and switches', () {
    final phone = Data()..exercise('custom-exercise', 'Тяга');
    final backup = Data()
      ..exercise('custom-exercise', 'Жим')
      ..plan('b', 'Push', slugs: ['custom-exercise'])
      ..workout('w', slugs: ['custom-exercise'])
      ..switched(1, 'w', 'custom-exercise', 'squat')
      ..switched(2, 'w', 'squat', 'custom-exercise');
    final plan = _plan(phone, backup);

    final slug = byId(plan.added, 'Exercise').keys.single;
    expect(slug, isNot('custom-exercise'));
    expect(
      {
        for (final row in byId(plan.added, 'WorkoutExercise').values)
          row['exerciseSlug'],
      },
      {slug},
    );
    final switches = byId(plan.added, 'ExerciseSwitch').values;
    expect(switches.first['fromSlug'], slug);
    expect(switches.last['toSlug'], slug);
    expect(plan.unknownSlugs, {'squat'});
    expect(plan.contents.ownExercises, 1);
  });

  test('a renamed own exercise takes the older workouts with it', () {
    final phone = Data()
      ..exercise('custom-row', 'Seal row')
      ..workout('w1', slugs: ['custom-row']);
    final backup = Data()
      ..exercise('custom-row', 'Row')
      ..workout('w1', slugs: ['custom-row'])
      ..workout('w2', slugs: ['custom-row']);

    final plan = planMerge(phone: phone.rows, backup: backup.rows);

    expect(byId(plan.added, 'Exercise'), isEmpty);
    expect(
      byId(plan.added, 'WorkoutExercise')['w2-e0']!['exerciseSlug'],
      'custom-row',
    );
    expect(plan.contents.changed, 0);
  });

  group('body weights', () {
    final day = DateTime(2026, 3, 4);

    test('fill the days that the phone has none for', () {
      final phone = Data()
        ..weight('health:1', day.add(const Duration(hours: 23)), 80)
        ..weight('taken', DateTime(2025), 79);
      final backup = Data(user: 'other')
        ..weight('a', day.add(const Duration(minutes: 1)), 70, user: 'other')
        ..weight('taken', DateTime(2026, 3, 5, 0, 1), 71, user: 'other')
        ..weight('c', DateTime(2026, 3, 3, 23, 59), 72, user: 'other');
      final added = byId(_plan(phone, backup).added, 'WeightEntry');

      expect({for (final row in added.values) row['value']}, {71.0, 72.0});
      expect(added.keys.toSet(), {'c', otherId('taken')});
      expect({for (final row in added.values) row['userDataId']}, {'me'});
    });

    test('are the one the app shows of a day', () {
      final backup = Data()
        ..weight('health:1', day.add(const Duration(hours: 20)), 1)
        ..weight('late', day.add(const Duration(hours: 9)), 3)
        ..weight('early', day.add(const Duration(hours: 8)), 2);
      expect(byId(_plan(Data(), backup).added, 'WeightEntry').keys, ['late']);
    });

    test('of the health app are still told as such with another id', () {
      final phone = Data()..weight('health:1', DateTime(2025), 79);
      final backup = Data()..weight('health:1', day, 70);
      expect(byId(_plan(phone, backup).added, 'WeightEntry').keys, [
        'health:${otherId('health:1')}',
      ]);
    });

    test('wait for a profile if there is none', () {
      final backup = Data(user: 'other')..weight('a', day, 70, user: 'other');
      final added = _plan(Data.empty()..workout('w'), backup).added;
      expect(byId(added, 'WeightEntry')['a']!['userDataId'], 'other');
    });
  });

  test('the profile and unsaved changes stay as they are', () {
    final backup = Data(user: 'other', restSeconds: 60)
      ..add('PlanDraft', {'planId': 'p', 'content': '{}', 'changedAt': ''});
    expect(_plan(Data(), backup).isEmpty, isTrue);
  });

  test('a time that cannot be read is refused', () {
    final backup = Data()..weight('a', DateTime(2026), 70);
    backup['WeightEntry'].single['timestamp'] = 'yesterday';
    expect(() => _plan(Data(), backup), throwsFormatException);
  });

  test('two plans are the same if they write the same', () {
    final backup = Data()
      ..workout('w', cover: 'a.png')
      ..plan('p', 'Push', cover: 'b.png')
      ..exercise('custom-sled', 'Sled', image: 'c.png');
    final plan = _plan(Data(), backup);
    expect(plan.isSameAs(_plan(Data()..workout('x'), backup)), isTrue);
    expect(plan.isSameAs(_plan(Data()..plan('x', 'X'), backup)), isFalse);
    expect(plan.isSameAs(_plan(Data()..workout('w'), backup)), isFalse);

    expect(plan.pictures, {'a.png', 'b.png', 'c.png'});
    final named = plan.withPictures({'a.png': 'x.png', 'c.png': 'z.png'});
    expect(named.pictures, {'x.png', 'b.png', 'z.png'});
    expect(named.isSameAs(plan), isFalse);
  });

  test('a phone has own data once a person did anything', () {
    final readyMade = Data();
    _readyMade(readyMade, 'r');
    expect(hasOwnData(readyMade.rows), isFalse);
    expect(
      hasOwnData((Data()..exercise('squat', 'S', own: false)).rows),
      isFalse,
    );
    for (final data in [
      Data()..workout('w'),
      Data()..workout('w', status: 1),
      Data()..plan('p', 'Mine'),
      Data()..folder('f', 'Gym'),
      Data()..exercise('custom-sled', 'Sled'),
      Data()..weight('a', DateTime(2026), 70),
    ]) {
      expect(hasOwnData(data.rows), isTrue);
    }
  });

  test('an added exercise brings its switch into the gym of the phone', () {
    Row machine(String gym, String slug) => {
      'gymId': gym,
      'exerciseSlug': slug,
      'loadsPlates': 1,
    };
    final plan = _plan(
      Data()..add('Gym', {'id': 'here'}),
      Data()
        ..add('Gym', {'id': 'there'})
        ..exercise('custom-sled', 'Sled')
        ..add('GymMachine', machine('there', 'custom-sled'))
        ..add('GymMachine', machine('other', 'custom-sled'))
        ..add('GymMachine', machine('there', 'leg-press')),
    );

    expect(
      [
        for (final added in plan.added)
          if (added.table == 'GymMachine') added.row,
      ],
      [machine('here', 'custom-sled')],
    );
  });
}
