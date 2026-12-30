import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/services/merge/merge_exercises.dart';
import 'package:zenith/services/merge/merge_rows.dart';

import 'merge_fixtures.dart';

ExerciseMerge _merge(Data phone, Data backup) => ExerciseMerge(
  PhoneRows(phone.rows),
  backup['Exercise'],
  entries: backup['WorkoutExercise'],
);

void main() {
  test('a bundled exercise is the one of the phone, whatever it says', () {
    final merge = _merge(
      Data()..exercise('squat', 'Squat', own: false),
      Data()..exercise('squat', 'Back squat', own: false),
    );
    expect(merge.use('squat'), 'squat');
    expect(merge.added, isEmpty);
  });

  test('an own one with the same slug and name is one', () {
    final merge = _merge(
      Data()..exercise('custom-sled', 'Sled'),
      Data()..exercise('custom-sled', ' sled '),
    );
    expect(merge.use('custom-sled'), 'custom-sled');
    expect(merge.added, isEmpty);
  });

  test('an own one with the same name is one, the one still there first', () {
    final phone = Data()
      ..exercise('custom-sled', 'Sled', deleted: true)
      ..exercise('custom-sled-2', 'Sled');
    final merge = _merge(phone, Data()..exercise('custom-sled-9', 'SLED'));
    expect(merge.use('custom-sled-9'), 'custom-sled-2');
    expect(merge.added, isEmpty);
  });

  test('the same slug with another name gets a new slug', () {
    final backup = Data()..exercise('custom-exercise', 'Жим');
    final merge = _merge(Data()..exercise('custom-exercise', 'Тяга'), backup);

    final slug = merge.use('custom-exercise');

    expect(slug, startsWith('custom-exercise-'));
    expect(merge.added.single, {...backup['Exercise'].single, 'slug': slug});
    expect(merge.ownCount, 1);
    // The next time it is found by its name.
    final phone = Data()
      ..exercise('custom-exercise', 'Тяга')
      ..exercise(slug, 'Жим');
    expect(_merge(phone, backup).use('custom-exercise'), slug);
    expect(_merge(phone, backup).added, isEmpty);
  });

  group('renamed since the backup', () {
    Data side(String name, {String workout = 'w', String type = 'strength'}) =>
        Data()
          ..exercise('custom-row', name, type: type)
          ..workout(workout, slugs: ['custom-row']);

    test('it is the one of a workout that both have', () {
      final merge = _merge(side('Seal row'), side('Row'));
      expect(merge.use('custom-row'), 'custom-row');
      expect(merge.added, isEmpty);
    });

    test('it stays that one if another one took the old name', () {
      final phone = side('Seal row')..exercise('custom-row-2', 'Row');
      final merge = _merge(phone, side('Row'));
      expect(merge.use('custom-row'), 'custom-row');
    });

    test('without a workout that both have it is another one', () {
      final merge = _merge(side('Seal row'), side('Row', workout: 'other'));
      expect(merge.use('custom-row'), isNot('custom-row'));
      expect(merge.added.single['name'], 'Row');
    });

    test('a workout with another exercise there now says nothing', () {
      final phone = Data()
        ..exercise('custom-row', 'Seal row')
        ..workout('w', slugs: ['bench-press']);
      expect(_merge(phone, side('Row')).use('custom-row'), isNot('custom-row'));
    });

    test('reps still never go to minutes', () {
      final phone = side('Rowing', type: 'cardio');
      expect(_merge(phone, side('Row')).added, isEmpty);
      final merge = _merge(phone, side('Row'));
      expect(merge.use('custom-row'), isNot('custom-row'));
      expect(merge.added.single['type'], 'strength');
    });
  });

  test('names that are swapped lead to the right one', () {
    final merge = _merge(
      Data()
        ..exercise('a', 'One')
        ..exercise('b', 'Two'),
      Data()
        ..exercise('a', 'Two')
        ..exercise('b', 'One'),
    );
    expect((merge.use('a'), merge.use('b')), ('b', 'a'));
    expect(merge.added, isEmpty);
  });

  test('reps and minutes never share one exercise', () {
    final phone = Data()..exercise('custom-rope', 'Rope', type: 'cardio');
    final backup = Data()..exercise('custom-rope', 'Rope');
    // The kind was changed on the phone. Without a workout that needs it, a
    // second one would only be in the way.
    expect(_merge(phone, backup).added, isEmpty);

    final merge = _merge(phone, backup);
    final slug = merge.use('custom-rope');
    expect(slug, isNot('custom-rope'));
    expect(merge.added.single['type'], 'strength');
  });

  test('one only in the backup comes as it is', () {
    final backup = Data()..exercise('custom-sled', 'Sled', image: 'a.png');
    final merge = _merge(Data(), backup);
    expect(merge.added, backup['Exercise']);
    expect(merge.ownCount, 1);
  });

  test('a deleted or unknown bundled one comes only if it is needed', () {
    final backup = Data()
      ..exercise('custom-old', 'Old', deleted: true)
      ..exercise('retired', 'Retired', own: false);
    expect(_merge(Data(), backup).added, isEmpty);

    final merge = _merge(Data(), backup)
      ..use('custom-old')
      ..use('retired');
    expect(merge.added, backup['Exercise']);
    expect(merge.ownCount, 0);
  });

  test('a new slug is not one that the backup or another one has', () {
    final phone = Data()..exercise('x', 'Phone');
    final first = _merge(phone, Data()..exercise('x', 'Backup')).use('x');
    final merge = _merge(
      phone,
      Data()
        ..exercise('x', 'Backup')
        ..exercise(first, 'Third'),
    );
    expect({merge.use('x'), merge.use(first), 'x'}, hasLength(3));
    expect(merge.use(first), first);
  });

  test('a slug without an exercise stays and is told', () {
    final merge = _merge(Data(), Data());
    expect(merge.peek('gone'), 'gone');
    expect(merge.unknown, isEmpty);
    expect(merge.use('gone'), 'gone');
    expect(merge.unknown, {'gone'});
  });

  test('says which of the added ones had which slug', () {
    final merge = _merge(
      Data()..exercise('custom-sled', 'Another'),
      Data()
        ..exercise('custom-sled', 'Sled')
        ..exercise('custom-rope', 'Rope', deleted: true),
    );

    final added = merge.addedSlugs.single;
    expect(added.inBackup, 'custom-sled');
    expect(added.onPhone, merge.added.single['slug']);
    expect(added.onPhone, isNot('custom-sled'));
  });

  test('a slug that a left over switch names is taken', () {
    final merge = _merge(
      Data()..add('GymMachine', {'exerciseSlug': 'custom-sled'}),
      Data()..exercise('custom-sled', 'Sled'),
    );

    expect(merge.added.single['slug'], isNot('custom-sled'));
  });
}
