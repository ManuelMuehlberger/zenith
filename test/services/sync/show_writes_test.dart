import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/services/merge/merge_rows.dart';
import 'package:zenith/services/sync/part.dart';
import 'package:zenith/services/sync/phone_book.dart';
import 'package:zenith/services/sync/phone_parts.dart';
import 'package:zenith/services/sync/show_target.dart';
import 'package:zenith/services/sync/show_writes.dart';
import 'package:zenith/services/sync/stamp.dart';
import 'package:zenith/services/sync/sync_schema.dart';
import 'package:zenith/services/sync/sync_store.dart';

import 'random_edits.dart';
import 'sync_phones.dart';

void main() {
  final lab = PhoneLab();
  setUp(lab.setUp);
  tearDown(lab.tearDown);
  // After everything that the phones note.
  var time = DateTime(2026, 2).millisecondsSinceEpoch;
  String stamp([int phone = 1]) => Stamp.next(
    now: DateTime.fromMillisecondsSinceEpoch(++time),
    writer: '$phone' * 16,
  );

  Future<TestPhone> synced(String name) async {
    final phone = await lab.phone(name);
    await phone.db.delete('Gym');
    await SyncStore.create(phone.db);
    await SyncStore.write(phone.db, SyncValue.writer, name * 16);
    return phone;
  }

  Future<Book> noted(TestPhone phone) => phone.db.transaction((txn) async {
    final own = await PhoneBook.open(txn);
    await own.note(now: DateTime(2026));
    return own.book;
  });

  Future<ShowResult> show(TestPhone phone, Book book) =>
      phone.db.transaction((txn) async {
        final own = await PhoneBook.open(txn);
        await own.note(now: DateTime(2026));
        await own.take(book);
        return own.show(now: DateTime(2026), newId: () => 'new-profile');
      });

  /// Two rows in every table, with a value other than the usual in every
  /// column that is synced.
  Future<void> fill(TestPhone phone) async {
    Object value(String column, int row) {
      if (timeColumns.contains(column)) return '2026-01-0${row}T10:00:00.000';
      if (column == 'isArchived' || column == 'orderIndex') return row;
      if (wholeColumns.contains(column)) return 40 + row;
      if (realColumns.contains(column)) return row + .5;
      return '$column $row';
    }

    const owned = {
      'WorkoutTemplate': 'plan',
      'Workout': 'workout',
      'WorkoutExercise': 'entry',
      'WorkoutSet': 'set',
      'WorkoutAchievement': 'award',
      'WorkoutFolder': 'folder',
      'WeightEntry': 'weight',
      'Exercise': 'custom',
    };
    for (final table in syncedTables) {
      for (var row = 1; row <= (table == 'UserData' ? 1 : 2); row++) {
        await phone.db.insert(table, {
          for (final column in await phone.db.rawQuery(
            'PRAGMA table_info($table)',
          ))
            if (!(otherColumns[table]?.contains(column['name']) ?? false))
              '${column['name']}': value('${column['name']}', row),
          if (owned[table] case final name? when table != 'Exercise')
            'id': '$name$row',
          ...?{
            'Exercise': {'slug': 'custom-$row', 'isCustom': 1},
            'Gym': {'id': 'gym$row'},
            'UserData': {'id': 'me'},
            'GymMachine': {'gymId': 'gym1', 'exerciseSlug': 'custom-$row'},
            'WorkoutTemplate': {'folderId': 'folder$row', 'orderIndex': 0},
            'Workout': {'status': 2},
            'WorkoutExercise': {
              if (row == 1) 'workoutId': 'workout1',
              if (row == 2) 'workoutTemplateId': 'plan1',
            },
            'WorkoutSet': {'workoutExerciseId': 'entry$row', 'setIndex': 0},
            'WorkoutAchievement': {'workoutId': 'workout1'},
            'WeightEntry': {'userDataId': 'me'},
            'ExerciseSwitch': {
              'workoutId': 'workout1',
              'fromSlug': 'custom-1',
              'toSlug': 'custom-$row',
              'switchedAt': '2026-01-01T10:00:00.000',
            },
          }[table],
        });
      }
    }
  }

  test('every column of every table arrives', () async {
    final a = await synced('a');
    await fill(a);
    final b = await synced('b');
    final result = await show(b, await noted(a));
    expect(result.isChanged, isTrue);
    expectSameContent(await b.content(), await a.content());
    for (final table in syncedTables) {
      if (table == 'Exercise') continue;
      expect(
        (await b.rows)[table],
        hasLength((await a.rows)[table]!.length),
        reason: table,
      );
    }
    // A second time there is nothing to do.
    expect((await show(b, await noted(a))).isChanged, isFalse);
  });

  test(
    'a new profile gets an id of this phone, and the weights go to it',
    () async {
      final a = await synced('a');
      await fill(a);
      final b = await synced('b');
      await show(b, await noted(a));
      expect((await b.db.query('UserData')).single['id'], 'new-profile');
      for (final row in await b.db.query('WeightEntry')) {
        expect(row['userDataId'], 'new-profile');
      }

      // One that is there keeps its id.
      final c = await synced('c');
      await setUpProfile(c);
      await show(c, await noted(a));
      final id = (await c.db.query('UserData')).single['id'];
      expect(id, 'user-c');
      expect((await c.db.query('WeightEntry')).first['userDataId'], id);
    },
  );

  test('only what differs is written', () async {
    final a = await synced('a');
    await fill(a);
    final book = await noted(a);
    final phone = PhoneParts.of(await a.rows);
    ShowWrites writes(Book book) =>
        ShowWrites(ShowTarget(book, phone), newId: () => 'x');
    expect(writes(book).isEmpty, isTrue);
    expect(
      writes({
        ...book,
        'plan/plan1/name': Part(stamp(), '{"name":"x"}'),
      }).isEmpty,
      isFalse,
    );
    // Fields that this app does not know change nothing.
    final about = book['plan/plan1/name']!.value!;
    expect(
      writes({
        ...book,
        'plan/plan1/name': Part(stamp(), about.replaceFirst('{', '{"a":1,')),
        'plan/plan1/newer': Part(stamp(), '5'),
        'newer/x': Part(stamp(), '5'),
      }).isEmpty,
      isTrue,
    );
  });

  group('rows that were left over', () {
    late TestPhone b;
    late Book book;
    setUp(() async {
      final a = await synced('a');
      await fill(a);
      book = await noted(a);
      b = await synced('b');
      for (final (id, owner) in [('left', 'workout1'), ('entry2', 'nobody')]) {
        await b.db.insert('WorkoutExercise', {
          'id': id,
          'workoutId': owner,
          'exerciseSlug': 'squat',
        });
      }
      for (final (id, owner) in [
        ('left-set', 'left'),
        ('set1', 'nothing'),
        ('set9', 'entry1'),
      ]) {
        await b.db.insert('WorkoutSet', {
          'id': id,
          'workoutExerciseId': owner,
          'setIndex': 0,
        });
      }
      await b.db.insert('WorkoutAchievement', {
        for (final column in awardColumns.keys) column: 'left',
        'id': 'left',
        'workoutId': 'workout1',
      });
    });

    test('do not get into what comes', () async {
      await show(b, book);
      final rows = await b.rows;
      expect(
        {for (final row in rows['WorkoutExercise']!) row['id']},
        {'entry1', 'entry2'},
      );
      expect(
        {for (final row in rows['WorkoutSet']!) row['id']},
        {'set1', 'set2'},
      );
      expect(rows['WorkoutAchievement'], hasLength(2));
    });

    test('stay where nothing comes', () async {
      final before = await b.rows;
      await show(b, {});
      expect((await b.rows)['WorkoutExercise'], before['WorkoutExercise']);
      expect((await b.rows)['WorkoutSet'], before['WorkoutSet']);
    });
  });

  test('a running workout and all of it stays as it is', () async {
    final a = await synced('a');
    await fill(a);
    final book = await noted(a);
    final b = await synced('b');
    // The same ids as in the book, as a copied phone can have them.
    await b.db.insert('Workout', {'id': 'workout1', 'name': 'x', 'status': 1});
    await b.db.insert('WorkoutExercise', {
      'id': 'run',
      'workoutId': 'workout1',
      'exerciseSlug': 'squat',
    });
    await b.db.insert('WorkoutSet', {
      'id': 'set2',
      'workoutExerciseId': 'run',
      'setIndex': 0,
      'actualReps': 77,
    });
    Future<List<Row>> running() async => [
      ...await b.db.query('Workout', where: "id = 'workout1'"),
      ...await b.db.query('WorkoutExercise', where: "workoutId = 'workout1'"),
      ...await b.db.query('WorkoutSet', where: "workoutExerciseId = 'run'"),
    ];
    final before = await running();
    await show(b, book);
    expect(await running(), before);
    // The set that comes has its id already, and gets another one.
    final set = (await b.db.query(
      'WorkoutSet',
      where: "workoutExerciseId = 'entry2'",
    )).single;
    expect(set['id'], otherId('set2'));
    expect(
      await noted(b).then((book) => book['entry/entry2']!.value),
      book['entry/entry2']!.value,
    );
  });

  test(
    'a set in two exercises gets the same other id on every phone',
    () async {
      final a = await synced('a');
      await fill(a);
      final book = await noted(a);
      final both = {
        ...book,
        'entry/entry2': Part(
          stamp(2),
          book['entry/entry2']!.value!.replaceFirst('"set2"', '"set1"'),
        ),
      };
      final b = await synced('b');
      await show(a, both);
      await show(b, both);
      expectSameContent(await b.content(), await a.content());
      expect(
        {for (final row in await b.db.query('WorkoutSet')) row['id']},
        {'set1', otherId('set1')},
      );
    },
  );

  test('folders that share a place stay in order under a new name', () async {
    final a = await synced('a');
    for (final (id, name) in [('x', 'Gym'), ('y', 'Home')]) {
      await a.db.insert('WorkoutFolder', {
        'id': id,
        'name': name,
        'orderIndex': 0,
      });
    }
    final book = await noted(a);
    final name = book['folder/x']!.value!;
    final renamed = name.replaceFirst('Gym', 'Studio');
    expect(renamed, isNot(name));
    await show(a, {...book, 'folder/x': Part(stamp(2), renamed)});
    expect(
      [
        for (final row in await a.db.query(
          'WorkoutFolder',
          orderBy: 'orderIndex, name COLLATE NOCASE',
        ))
          row['name'],
      ],
      ['Studio', 'Home'],
    );
  });

  test('a plan whose folder is gone has none, and gets it back', () async {
    final a = await synced('a');
    await fill(a);
    final book = await noted(a);
    final folder = book['folder/folder1']!;
    final gone = {...book, 'folder/folder1': Part(stamp(2), null)};
    await show(a, gone);
    Future<Object?> folderOf(String plan) async => (await a.db.query(
      'WorkoutTemplate',
      where: 'id = ?',
      whereArgs: [plan],
    )).single['folderId'];
    expect(await folderOf('plan1'), isNull);
    // That is no change made on this phone.
    expect((await noted(a))['plan/plan1/place'], book['plan/plan1/place']);
    await show(a, {...gone, 'folder/folder1': Part(stamp(2), folder.value)});
    expect(await folderOf('plan1'), 'folder1');
  });

  test(
    'an exercise of a newer app is there by its name, and only added',
    () async {
      final a = await synced('a');
      await a.db.insert('Exercise', {
        'slug': 'new-press',
        'name': 'New press',
        'primaryMuscleGroup': 'Chest',
        'isCustom': 0,
      });
      await a.db.insert('Workout', {'id': 'w', 'name': 'x', 'status': 2});
      for (final slug in ['new-press', 'squat']) {
        await a.db.insert('WorkoutExercise', {
          'id': slug,
          'workoutId': 'w',
          'exerciseSlug': slug,
        });
      }
      final b = await synced('b');
      await b.db.update('Exercise', {'name': 'Mine'}, where: "slug = 'squat'");
      await show(b, await noted(a));
      Future<Object?> nameOf(String slug) async => (await b.db.query(
        'Exercise',
        where: 'slug = ?',
        whereArgs: [slug],
      )).single['name'];
      expect(await nameOf('new-press'), 'New press');
      expect(await nameOf('squat'), 'Mine');
    },
  );
}
