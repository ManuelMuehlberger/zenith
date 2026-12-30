import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/services/app_startup_service.dart';
import 'package:zenith/services/backup_merge.dart';
import 'package:zenith/services/database_helper.dart';

import 'merge_fixtures.dart';
import 'merge_harness.dart';

/// The app can be killed at any time. The files of that moment are kept at
/// every step, and the app is started with them.
void main() {
  final harness = MergeHarness();
  late List<Directory> killed;

  void copy(Directory from, Directory to) {
    to.createSync(recursive: true);
    for (final entry in from.listSync()) {
      final name = entry.uri.pathSegments.lastWhere((s) => s.isNotEmpty);
      if (entry is Directory) {
        copy(entry, Directory('${to.path}/$name'));
      } else {
        (entry as File).copySync('${to.path}/$name');
      }
    }
  }

  void snapshot() {
    final to = Directory('${harness.sandbox.path}/killed/${killed.length}');
    copy(Directory(harness.documents), to);
    killed.add(to);
  }

  setUp(() async {
    await harness.setUp();
    killed = [];
    final phone = Data()
      ..exercise('custom-a', 'Sled', image: 'a.png')
      ..workout('mine', slugs: ['custom-a'])
      ..workout('run', status: 1);
    await harness.phoneHas(phone);
    // Makes SQLite write to the file before the end of a transaction, as it
    // does with a long history.
    await (await harness.database).execute('PRAGMA cache_size = 1');
    harness
      ..phonePicture('a.png', [1])
      ..phonePicture('unknown.png', [7]);
    final backup = Data()..exercise('custom-b', 'Rope', image: 'a.png');
    for (var i = 0; i < 80; i++) {
      backup.workout('w$i', slugs: ['custom-b'], cover: 'c$i.jpg');
    }
    await harness.pick(
      backup,
      pictures: {
        'a.png': [2],
        'c1.jpg': [3],
        'c2.jpg': [4],
      },
    );
  });
  tearDown(harness.tearDown);

  Future<(Dump, Map<String, List<int>>)> state() async =>
      (await harness.dump(), harness.pictures());

  /// Starts the app with the files of [from] and returns what is there.
  Future<(Dump, Map<String, List<int>>)> started(Directory from) async {
    await DatabaseHelper().close();
    Directory(harness.documents).deleteSync(recursive: true);
    copy(from, Directory(harness.documents));
    await AppStartupService().prepareData();
    final now = await state();
    expect(
      harness.extraFiles.difference({
        'workout_tracker.db.good',
        // Every start with readable data leaves it.
        'exercise_pictures.cleaned',
        // SQLite takes one away that has nothing in it with the next write.
        'workout_tracker.db-journal',
      }),
      isEmpty,
    );
    return now;
  }

  Future<AddedBackup> add() async {
    final picked = (await harness.service.openBackup())!;
    final added = await picked.add();
    await picked.close();
    return added;
  }

  Future<void> check(
    (Dump, Map<String, List<int>>) before,
    (Dump, Map<String, List<int>>) after, {
    required int steps,
  }) async {
    expect(killed.length, greaterThan(steps));
    expect(before.$1, isNot(after.$1));
    var isAfter = false;
    var isCutOff = false;
    for (final (index, from) in killed.indexed) {
      isCutOff |= File('${from.path}/workout_tracker.db-journal').existsSync();
      final (rows, pictures) = await started(from);
      final hasAll = rows['Workout']!.length == after.$1['Workout']!.length;
      if (hasAll) isAfter = true;
      // Once it counts it never goes back.
      expect(hasAll, isAfter, reason: 'step $index');
      final expected = hasAll ? after : before;
      expect(rows, expected.$1, reason: 'rows at step $index');
      expect(pictures, expected.$2, reason: 'pictures at step $index');
    }
    expect(isAfter, isTrue);
    expect(isCutOff, isTrue, reason: 'no step was inside a write');
  }

  test('adding is all there or not at all, at every step', () async {
    final before = await state();
    harness.onStep = snapshot;
    await add();
    harness.onStep = null;
    snapshot();
    final after = await state();
    expect(after.$2.keys, containsAll(['a.png', 'a-2.png', 'c1.jpg']));
    await check(before, after, steps: 9);
  });

  test('taking it back is all done or not at all, at every step', () async {
    final before = await state();
    final added = await add();
    final after = await state();
    harness.onStep = snapshot;
    await harness.service.takeBack(added);
    harness.onStep = null;
    snapshot();
    expect((await state()).$1, before.$1);
    expect((await state()).$2, before.$2);
    await check(after, before, steps: 9);
  });

  test('a pick that was cut off leaves nothing', () async {
    final before = await state();
    harness.onStep = snapshot;
    final picked = (await harness.service.openBackup())!;
    snapshot();
    await picked.close();
    for (final from in killed) {
      final now = await started(from);
      expect(now.$1, before.$1);
      expect(now.$2, before.$2);
    }
  });
}
