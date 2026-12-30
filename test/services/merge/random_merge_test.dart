import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite/sqflite.dart';
import 'package:zenith/services/merge/merge_rows.dart';
import 'package:zenith/services/merge/read_rows.dart';

import 'merge_fixtures.dart';
import 'merge_harness.dart';
import 'random_data.dart';

/// What a person sees of a workout, with everything that names something else
/// said by what it names.
Object _said(Rows rows, Row workout) {
  Object exercise(Object? slug) {
    final row = rows['Exercise']!.where((row) => row['slug'] == slug);
    return row.isEmpty
        ? 'unknown $slug'
        : (textKey(row.first['name']), row.first['type']);
  }

  List<Object?> without(Row row, Set<String> columns) => [
    for (final column in row.keys.toList()..sort())
      if (!columns.contains(column)) (column, row[column]),
  ];
  return [
    // A picture can get another name, that is looked at elsewhere.
    ...without(workout, {'id', 'templateId', 'folderId', 'coverImage'}),
    workout['coverImage'] == null,
    for (final done in rows['WorkoutExercise']!)
      if (done['workoutId'] == workout['id']) ...[
        exercise(done['exerciseSlug']),
        ...without(done, {'id', 'workoutId', 'exerciseSlug'}),
        for (final set in rows['WorkoutSet']!)
          if (set['workoutExerciseId'] == done['id'])
            ...without(set, {'id', 'workoutExerciseId'}),
      ],
    for (final award in rows['WorkoutAchievement']!)
      if (award['workoutId'] == workout['id'])
        ...without(award, {'id', 'workoutId'}),
  ];
}

/// [backup] with the names that the phone has given its own exercises since. An
/// entry that both have, with the same slug, says that they are the same.
Rows _renamed(Rows backup, Rows phone) {
  final entries = {
    for (final row in phone['WorkoutExercise']!)
      (row['id'], row['exerciseSlug']),
  };
  final shared = {
    for (final row in backup['WorkoutExercise']!)
      if (entries.contains((row['id'], row['exerciseSlug'])))
        row['exerciseSlug'],
  };
  Row nameOf(Row row) {
    final here = phone['Exercise']!.where(
      (own) =>
          shared.contains(row['slug']) &&
          own['slug'] == row['slug'] &&
          own['type'] == row['type'] &&
          own['isCustom'] == 1,
    );
    return here.isEmpty ? row : {...row, 'name': here.first['name']};
  }

  return {
    ...backup,
    'Exercise': [for (final row in backup['Exercise']!) nameOf(row)],
  };
}

List<Object> _switches(Rows rows, Object? workout) {
  Object? name(Object? slug) {
    final row = rows['Exercise']!.where((row) => row['slug'] == slug);
    return row.isEmpty ? slug : textKey(row.first['name']);
  }

  return [
    for (final row in rows['ExerciseSwitch']!)
      if (row['workoutId'] == workout)
        (name(row['fromSlug']), name(row['toSlug']), row['switchedAt']),
  ];
}

/// Links that name nothing, by table and column.
Map<String, int> _orphans(Rows rows) => {
  for (final (:table, :column, :parent) in parentColumns)
    '$table.$column': rows[table]!
        .where(
          (row) =>
              row[column] != null &&
              rows[parent]!.every((other) => other['id'] != row[column]),
        )
        .length,
};

void main() {
  final harness = MergeHarness();
  setUp(harness.setUp);
  tearDown(harness.tearDown);

  Future<Rows> stored() async => {
    for (final table in mergedTables.keys) table: await harness.rows(table),
  };

  Future<void> check(int seed) async {
    final reason = 'seed $seed';
    final pair = RandomPair(seed);
    await harness.phoneHas(pair.phone);
    harness.clearPictures();
    pair.phonePictures.forEach(harness.phonePicture);
    await harness.pick(pair.backup, pictures: pair.pictures);
    final before = await harness.dump();
    final rowsBefore = await stored();
    final picturesBefore = harness.pictures();

    final file = await openDatabase(harness.picked!, singleInstance: false);
    final inBackup = _renamed(await readRows(file), rowsBefore);
    await file.close();
    final picked = (await harness.service.openBackup())!;
    final contents = picked.contents;
    final added = await picked.add();
    await picked.close();

    final after = await harness.dump();
    final rows = await stored();
    // Untouched, but for the ready-made plans that make way.
    expectUntouched(
      before,
      after,
      reason: reason,
      except: (table, row) =>
          const {
            'WorkoutTemplate',
            'WorkoutExercise',
            'WorkoutSet',
          }.contains(table) &&
          pair.readyMade.any((id) => row.contains('|id=$id')),
    );
    for (final id in pair.readyMade) {
      final parts = [
        for (final MapEntry(key: table, value: list) in rowsBefore.entries)
          for (final row in list)
            if ('${row['id']}'.startsWith(id))
              rows[table]!.any((now) => now['id'] == row['id']),
      ];
      expect(parts.toSet(), hasLength(1), reason: '$reason: half of $id');
      if (!parts.first) {
        expect(
          rowsBefore['Workout']!.where((row) => row['templateId'] == id),
          isEmpty,
          reason: '$reason: $id was used',
        );
      }
    }

    // Complete.
    final hadIds = {for (final row in rowsBefore['Workout']!) row['id']};
    var missing = 0;
    for (final workout in pair.backup['Workout']) {
      final id = workout['id']! as String;
      final now = rows['Workout']!.where(
        (row) => row['id'] == id || row['id'] == otherId(id),
      );
      if (workout['status'] != 2) {
        expect(now.length, hadIds.contains(id) ? 1 : 0, reason: reason);
        continue;
      }
      expect(now, hasLength(1), reason: '$reason: $id');
      if (hadIds.contains(id)) continue;
      missing++;
      final full = inBackup['Workout']!.singleWhere((row) => row['id'] == id);
      expect(
        _said(rows, now.single),
        _said(inBackup, full),
        reason: '$reason: $id',
      );
      final switches = _switches(rows, now.single['id']);
      for (final one in _switches(inBackup, id)) {
        expect(switches, contains(one), reason: '$reason: $id');
      }
    }
    expect(contents.isPhoneEmpty || contents.onlyInBackup == missing, isTrue);
    expect(
      rows['Workout']!.length,
      rowsBefore['Workout']!.length + missing,
      reason: reason,
    );

    // An exercise that came takes plates as one like it in the backup did,
    // and no other switch changed.
    Object like(Row row) => (textKey(row['name']), row['type']);
    Object? plates(Rows of, Object? slug) => of['GymMachine']!
        .where((row) => row['exerciseSlug'] == slug)
        .firstOrNull?['loadsPlates'];
    final had = {for (final row in rowsBefore['Exercise']!) row['slug']};
    for (final row in rows['Exercise']!) {
      if (had.contains(row['slug'])) continue;
      expect(
        {
          for (final other in inBackup['Exercise']!)
            if (like(other) == like(row)) plates(inBackup, other['slug']),
        },
        contains(plates(rows, row['slug'])),
        reason: '$reason: $row',
      );
    }
    for (final slug in had) {
      expect(plates(rows, slug), plates(rowsBefore, slug), reason: reason);
    }

    // No new orphan, no id twice, one weight for each new day.
    expect(_orphans(rows), _orphans(rowsBefore), reason: reason);
    for (final MapEntry(key: table, value: column) in mergedTables.entries) {
      final ids = [for (final row in rows[table]!) row[column]];
      expect(ids.toSet(), hasLength(ids.length), reason: '$reason: $table');
    }
    Object day(Row row) => '${row['timestamp']}'.substring(0, 10);
    final days = {for (final row in rowsBefore['WeightEntry']!) day(row)};
    final newDays = [
      for (final row in rows['WeightEntry']!.skip(
        rowsBefore['WeightEntry']!.length,
      ))
        day(row),
    ];
    expect(newDays.toSet(), hasLength(newDays.length), reason: reason);
    expect(days.intersection(newDays.toSet()), isEmpty, reason: reason);
    expect(
      {...days, ...newDays},
      {...days, for (final row in pair.backup['WeightEntry']) day(row)},
      reason: reason,
    );

    // Pictures: none of the phone changed.
    final pictures = harness.pictures();
    for (final MapEntry(:key, :value) in picturesBefore.entries) {
      expect(pictures[key], value, reason: '$reason: $key');
    }

    // Again: nothing to add.
    final again = (await harness.service.openBackup())!;
    if (!again.contents.isPhoneEmpty) {
      expect(again.contents.hasNothingNew, isTrue, reason: reason);
    }
    await again.add();
    await again.close();
    expect(await harness.dump(), after, reason: '$reason: added twice');
    expect(harness.pictures(), pictures, reason: reason);

    // Undo.
    await harness.service.takeBack(added);
    expect(await harness.dump(), before, reason: '$reason: undo');
    expect(harness.pictures(), picturesBefore, reason: '$reason: undo');
    expect(harness.extraFiles, {'workout_tracker.db.good'}, reason: reason);
  }

  const seeds = 400;
  // Few in each, as every one writes files, and the disk of a server can stall.
  const inOne = 10;
  for (var from = 0; from < seeds; from += inOne) {
    test(
      'seeds $from to ${from + inOne - 1} are added without a loss',
      () async {
        for (var seed = from; seed < from + inOne; seed++) {
          try {
            await check(seed);
          } catch (_) {
            // ignore: avoid_print
            print('Failed with seed $seed');
            rethrow;
          }
        }
      },
    );
  }

  test('the random data has every case', () {
    var clashes = 0, sameNames = 0, running = 0, orphans = 0, readyMade = 0;
    for (var seed = 0; seed < seeds; seed++) {
      final RandomPair(:phone, :backup, readyMade: ready) = RandomPair(seed);
      Set<Object?> ids(Data data, String table) => {
        for (final row in data[table]) row['id'],
      };
      final onPhone = ids(phone, 'WorkoutSet');
      if (ids(
        backup,
        'WorkoutSet',
      ).any((id) => '$id'.startsWith('shared') && onPhone.contains(id))) {
        clashes++;
      }
      if (_orphans(phone.rows).values.any((count) => count > 0)) orphans++;
      if (phone['Workout'].any((row) => row['status'] == 1)) running++;
      if (ready.isNotEmpty) readyMade++;
      final names = {for (final row in phone['WorkoutTemplate']) row['name']};
      if (backup['WorkoutTemplate'].any((row) => names.contains(row['name']))) {
        sameNames++;
      }
    }
    for (final count in [clashes, sameNames, running, orphans, readyMade]) {
      expect(count, greaterThan(30));
    }
  });
}
