import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite/sqflite.dart';
import 'package:zenith/services/export_import_service.dart';
import 'package:zenith/services/picked_backup.dart';
import 'package:zenith/services/sync/brake.dart';
import 'package:zenith/services/sync/earlier_days.dart';
import 'package:zenith/services/sync/envelope.dart';
import 'package:zenith/services/sync/place.dart';
import 'package:zenith/services/sync/sync_engine.dart';
import 'package:zenith/services/sync/sync_setup.dart';
import 'package:zenith/services/sync/sync_store.dart';
import 'package:zenith/services/sync/sync_switch.dart';

import '../merge/merge_fixtures.dart';
import 'faulty_place.dart';
import 'sync_phones.dart';
import 'sync_world.dart';
import 'synced_app.dart';

/// Looking at an earlier day, and restoring by hand while phones sync. The
/// comparing, adding and replacing are those of any backup.
void main() {
  final app = SyncedApp();
  final harness = app.harness;
  setUp(app.setUp);
  tearDown(harness.tearDown);

  EarlierDays days() => EarlierDays(app.place, app.around);
  Future<PickedBackup> open(EarlierDay day) => harness.service.openWritten(
    (path) => days().write(day, path),
    savedAt: day.savedAt,
  );
  Future<void> deleteWorkout(String id) async {
    final db = await harness.database;
    await db.rawDelete(
      'DELETE FROM WorkoutSet WHERE workoutExerciseId IN '
      '(SELECT id FROM WorkoutExercise WHERE workoutId = ?)',
      [id],
    );
    await db.delete('Workout', where: 'id = ?', whereArgs: [id]);
    await db.delete('WorkoutExercise', where: 'workoutId = ?', whereArgs: [id]);
  }

  test('all files are listed, the latest first, with their phones', () async {
    await harness.phoneHas(app.own());
    await app.join();
    app.otherSaves(Data()..workout('there'), 2);
    await app.engine.run();
    app.place.files['notes.txt'] = Uint8List(1);
    final all = await days().list();
    expect(
      [for (final day in all) (day.phone, day.isBeforeJoin)],
      [('Phone', false), ('Phone', true), ('Other', false), ('Other', false)],
    );
    expect(all.first.savedAt.year, 2026);
    expect(all.first.savedAt.isBefore(all[1].savedAt), isFalse);
  });

  test('what was deleted is brought back from an earlier day', () async {
    await harness.phoneHas(app.own());
    await app.join();
    final before = await harness.dump();
    await deleteWorkout('here');
    await app.engine.run();
    // The other phone has seen that, so it is gone everywhere.
    final day = (await days().list())[1];
    final now = await harness.dump();
    final picked = await open(day);
    expect(await harness.dump(), now, reason: 'looking changes nothing');
    expect(picked.contents.onlyInBackup, 1);
    expect(picked.contents.savedAt, day.savedAt);
    await picked.add();
    await picked.close();
    expect(await app.workouts(), {'here', 'running', 'there'});
    final report = await app.engine.run();
    expect(report.outcome, SyncOutcome.done);
    expect(await app.workouts(), {'here', 'running', 'there'});
    final book = await SyncStore.readBook(await harness.database);
    expect(book['workout/here/life']!.isGone, isFalse);
    final sets = (await harness.dump())['WorkoutSet']!;
    expect(sets.length, before['WorkoutSet']!.length);
    expect(
      harness.extraFiles.where((name) => name.contains('import')),
      isEmpty,
    );
  });

  test('the day before joining can be opened', () async {
    await harness.phoneHas(app.own());
    await app.join();
    final day = (await days().list()).singleWhere((day) => day.isBeforeJoin);
    final picked = await open(day);
    expect(picked.contents.onlyInBackup, 0);
    expect(picked.contents.onlyOnPhone, 1);
    await harness.service.replaceWithOpened();
    expect(await app.workouts(), {'here'});
  });

  test('a copy of an earlier day has all of it and nothing else', () async {
    final data = app.own()
      ..exercise('custom-a', 'Sled')
      ..workout('own', slugs: ['custom-a'])
      ..award('a1', 'own')
      ..switched(1, 'own', 'squat', 'custom-a');
    await harness.phoneHas(data);
    await app.join();
    final expected = await _contentAt(harness.live);
    final day = (await days().list()).first;
    for (final table in ['Workout', 'WorkoutTemplate', 'WeightEntry']) {
      await (await harness.database).delete(table);
    }
    await harness.insertAll(
      await harness.database,
      (Data.empty()
            ..exercise('custom-new', 'New')
            ..workout('new', slugs: ['custom-new']))
          .rows,
    );
    late Map<String, List<String>> content;
    await (await harness.service.openWritten((path) async {
      await days().write(day, path);
      content = await _contentAt(path);
    })).close();
    expectSameContent(content, expected);
    expect(await app.workouts(), {'new'});
  });

  test('pictures that are only in the place come first', () async {
    await harness.phoneHas(app.own());
    final cover = File('${harness.documents}/exercise_pictures/cover_p.jpg')
      ..createSync(recursive: true)
      ..writeAsBytesSync([1, 2, 3]);
    await app.join();
    final day = (await days().list()).first;
    cover.deleteSync();
    await (await open(day)).close();
    expect(cover.readAsBytesSync(), [1, 2, 3]);
    // A day can be opened without them.
    cover.deleteSync();
    app.place.files.removeWhere((name, _) => name.startsWith('picture'));
    await (await open(day)).close();
    expect(cover.existsSync(), isFalse);
  });

  test('a file that cannot be read changes nothing', () async {
    await harness.phoneHas(app.own());
    await app.join();
    final before = await harness.dump();
    final day = (await days().list()).first;
    final bytes = app.place.files[day.file]!;
    app.place.files[day.file] = Uint8List.sublistView(bytes, 0, 300);
    await expectLater(open(day), throwsA(isA<BadFile>()));
    app.place.faultOf = (_) => Fault.offline;
    await expectLater(open(day), throwsA(isA<PlaceError>()));
    app.place.faultOf = null;
    expect(await harness.dump(), before);
    expect(File(harness.files.staged).existsSync(), isFalse);
    await expectLater(
      harness.service.openWritten((path) async {
        File(path).writeAsStringSync('no database');
      }),
      throwsA(isA<BackupRejectedException>()),
    );
    expect(await harness.dump(), before);
  });

  group('a backup that replaces everything while phones sync', () {
    /// The phone has two more workouts than its backup, and restores that.
    setUp(() async {
      await harness.phoneHas(app.own());
      await app.join();
      await harness.service.exportData();
      await harness.insertAll(
        await harness.database,
        (Data.empty()..workout('since', at: DateTime(2026, 5))).rows,
      );
      await app.engine.run();
      final cover = File('${harness.documents}/exercise_pictures/cover_s.jpg')
        ..createSync(recursive: true);
      await (await harness.database).update('Workout', {
        'coverImage': 'cover_s.jpg',
      }, where: "id = 'since'");
      expect(await harness.service.importData(), isTrue);
      expect(cover.existsSync(), isTrue, reason: 'others may want it');
      expect(await app.workouts(), {'here', 'running', 'there'});
      expect(await app.switcher.status, SyncStatus.replaced);
    });

    test('can be put together with the place', () async {
      await app.join();
      expect(await app.workouts(), {'here', 'running', 'there', 'since'});
    });

    test('can count everywhere: the others ask, then have the same', () async {
      final files = {...app.place.files};
      final offer = await SyncSetup(app.place, app.around).offer(app.book);
      // What would be deleted is said before.
      expect(offer.contents.onlyOnPhone, 1);
      final before = await harness.dump();
      await app.join(way: JoinWay.phoneCounts);
      final now = await harness.dump();
      for (final MapEntry(:key, :value) in before.entries) {
        expect(now[key], value, reason: key);
      }
      final book = await SyncStore.readBook(await harness.database);
      expect(book['workout/since/life']!.isGone, isTrue);
      expect(book['workout/there/life']!.isGone, isFalse);
      expect(app.place.files.keys, containsAll(files.keys));
    });
  });

  test(
    'a backup that counts everywhere is asked about on the others',
    () async {
      final lab = PhoneLab();
      await lab.setUp();
      final world = SyncWorld(lab, 1);
      final a = await world.phoneWith('a', Data()..workout('w0'));
      await a.begin();
      final data = Data()..plan('p', 'Push');
      for (var i = 0; i < 12; i++) {
        data.workout('w$i', at: DateTime(2026, 1, i + 1));
      }
      final b = await world.phoneWith('b', data);
      await a.sync();
      await b.join();
      await world.settle();
      expect(await a.phone.db.query('Workout'), hasLength(12));
      final old = await world.phoneWith('c', Data()..workout('w0', kg: 100));
      final content = await old.content;
      world.time = world.time.add(const Duration(days: 1));
      final result = await old.setup.join(
        await old.offer,
        way: JoinWay.phoneCounts,
      );
      expect(result.outcome, JoinOutcome.done);
      expectSameContent(await old.content, content);
      await old.sync();
      final report = await a.sync();
      expect(report.question!.workouts, 11);
      expect(await a.phone.db.query('Workout'), hasLength(12));
      await world.settle(answer: BrakeAnswer.delete);
      for (final phone in [a, b, old]) {
        expectSameContent(await phone.content, content);
      }
      await lab.tearDown();
    },
  );
}

Future<Map<String, List<String>>> _contentAt(String path) async {
  final db = await openDatabase(path, readOnly: true, singleInstance: false);
  try {
    return await contentOf(db);
  } finally {
    await db.close();
  }
}
