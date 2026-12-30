import 'dart:async';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:zenith/app/app_scope.dart';
import 'package:zenith/app/app_shell.dart';
import 'package:zenith/app/app_start.dart';
import 'package:zenith/app/zenith_app.dart';
import 'package:zenith/domain/insights.dart';
import 'package:zenith/domain/stores.dart';
import 'package:zenith/features/first_start/first_start_page.dart';
import 'package:zenith/data/backup_store.dart';
import 'package:zenith/data/phone_store.dart';
import 'package:zenith/main.dart';
import 'package:zenith/services/bundled_exercises.dart';
import 'package:zenith/services/database_helper.dart';
import 'package:zenith/services/export_import_service.dart';
import 'package:zenith/services/workout_session_service.dart';

import '../helpers/redesign_checks.dart';
import '../helpers/test_database.dart';
import '../helpers/version18.dart';

/// The app on the real stores and database, used as a person would.

final class _Picked extends PlatformFile {
  _Picked(this.path);

  @override
  final String path;

  @override
  Never noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

/// Lets the database and files answer and the animations end. A running
/// workout has clocks, so this cannot wait until nothing moves.
Future<void> _settle(WidgetTester tester) async {
  for (var round = 0; round < 12; round++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 15)),
    );
    await tester.pump(const Duration(milliseconds: 300));
  }
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.tap(finder);
  await _settle(tester);
}

Future<void> _start(
  WidgetTester tester, {
  required DateTime Function() now,
  ExportImportService? backupService,
}) async {
  // High enough that nothing has to be scrolled to.
  tester.view
    ..devicePixelRatio = 2
    ..physicalSize = const Size(800, 4000);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    AppStart(
      key: UniqueKey(),
      open: (failed) =>
          openZenith(failed, now: now, backupService: backupService),
      readAppearance: StoredPhoneStore.readAppearance,
      saveBackup: () => saveDatabaseFile(service: backupService),
      restoreBackup: () => restoreDatabaseFile(service: backupService),
    ),
  );
  await _until(
    tester,
    () => tester.any(find.byType(ZenithApp)),
    reason: 'the app did not start',
  );
}

/// Runs database work in the zone of the app and waits for it. Waiting outside
/// that zone would not let it go on.
Future<T> _run<T>(WidgetTester tester, Future<T> Function() work) async {
  T? result;
  Object? error;
  var done = false;
  unawaited(
    work().then(
      (value) {
        result = value;
        done = true;
      },
      onError: (Object failure) {
        error = failure;
        done = true;
      },
    ),
  );
  for (var round = 0; round < 40 && !done; round++) {
    await _settle(tester);
  }
  expect(done, isTrue, reason: 'the database did not answer');
  expect(error, isNull);
  return result as T;
}

/// Closes the app as the system would: nothing stays in memory.
Future<void> _close(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await _run(tester, () async {
    await WorkoutSessionService.instance.clearActiveSession();
    await DatabaseHelper().close();
  });
}

/// Goes on as soon as [met]. How long files and the database take depends on
/// how busy the computer is, so a fixed wait would be too short at times.
Future<void> _until(
  WidgetTester tester,
  bool Function() met, {
  required String reason,
}) async {
  for (var round = 0; round < 100 && !met(); round++) {
    await _settle(tester);
  }
  expect(met(), isTrue, reason: reason);
  await _settle(tester);
}

AppStores _stores(WidgetTester tester, Type page) =>
    AppScope.of(tester.element(find.byType(page)));

/// A new user who takes the ready-made push, pull and legs workouts.
Future<void> _firstStart(WidgetTester tester) async {
  await _tap(tester, find.text('Get started'));
  await tester.enterText(find.byType(EditableText), 'Alex');
  await tester.pump();
  await _tap(tester, find.text('Continue'));
  await _tap(tester, find.bySemanticsLabel('Female figure'));
  await _tap(tester, find.text('Continue'));
  // Body weight, the gym, then the weekly goal, all as offered.
  await _tap(tester, find.text('Continue'));
  await _tap(tester, find.text('Continue'));
  await _tap(tester, find.text('Continue'));
  await _tap(tester, find.text('Push, pull, legs'));
  await _tap(tester, find.text('Continue'));
  await _until(
    tester,
    () => tester.any(find.byType(AppShell)),
    reason: 'the first start did not end',
  );
}

/// Picks [path] when a backup is restored.
ExportImportService _backupFrom(String path) =>
    ExportImportService.withDependencies(
      databaseHelper: DatabaseHelper(),
      pickFile: ({required type}) async => _Picked(path),
    );

/// A version 18 database at [path] with the data of [_fill].
Future<void> _oldData(WidgetTester tester, String path, String picture) =>
    tester.runAsync(() => createVersion18(path, (db) => _fill(db, picture)));

/// Everything of [_fill], as the stores and the tabs show it.
Future<void> _expectOldData(WidgetTester tester, String picture) async {
  final stores = _stores(tester, AppShell);
  expect(stores.profile.profile!.name, 'Sam');
  expect(stores.history.workouts.single.name, 'Old push');
  expect(stores.plans.folders.single.name, 'Travel');
  expect(
    {for (final plan in stores.plans.plans) plan.name: plan.folderId},
    {'Hotel': 'travel', 'Loose': null},
  );
  final own = stores.exercises.byId('custom-carry')!;
  expect((own.name, own.imagePath), ('Carry', picture));
  expect(await _run(tester, () => countRows('WeightEntry')), 2);
  // Its cover in the month of Home.
  expect(find.bySemanticsLabel(RegExp('Old push')), findsWidgets);
  expect(find.text('1 workout'), findsWidgets);

  await _tap(tester, find.text('Workouts').last);
  expect(find.text('Loose'), findsOneWidget);
  expect(find.text('Travel'), findsOneWidget);
  expect(find.text('Push day'), findsNothing);

  await _tap(tester, find.text('Insights').last);
  expect(find.text('1 workout'), findsWidgets);
}

void main() {
  useTestDatabase();
  setUpAll(loadZenithFonts);

  var time = DateTime(2026, 12, 22, 18);
  DateTime now() => time;

  setUp(() {
    // A cached file of an earlier test belongs to its zone and never answers.
    rootBundle.clear();
    time = DateTime(2026, 12, 22, 18);
  });

  testWidgets('first start, a workout with a restart, and its results', (
    tester,
  ) async {
    await _start(tester, now: now);
    await _firstStart(tester);
    expect(find.byType(AppShell), findsOneWidget);

    await _tap(tester, find.text('Start workout').hitTestable().first);
    await _tap(tester, find.text('Log set 1'));
    time = time.add(const Duration(minutes: 1));

    await _close(tester);
    await _start(tester, now: now);

    // Still running: the bar shows where the workout is.
    expect(find.byType(FirstStartPage), findsNothing);
    await _tap(tester, find.text('Set 2 of 4'));
    // The rest still runs.
    await _tap(tester, find.text('Skip'));
    await _tap(tester, find.text('Log set 2'));
    time = time.add(const Duration(minutes: 30));
    await _tap(tester, find.text('Finish'));
    await _tap(tester, find.text('Finish workout'));
    await _tap(tester, find.text('Done'));

    final stores = _stores(tester, AppShell);
    expect(stores.session.current, isNull);
    expect(stores.history.workouts.single.exercises.single.sets, hasLength(2));
    expect(find.text('Set 3 of 4'), findsNothing);
    expect(find.text('1 workout'), findsWidgets);

    // Today's cover in the month opens the workout.
    await _tap(tester, find.bySemanticsLabel(RegExp('^Today, Push day')));
    final done = stores.history.workouts.single.exercises.single;
    expect(find.text(done.exercise.name), findsWidgets);
    await _tap(tester, find.bySemanticsLabel('Back'));

    await _tap(tester, find.text('Insights').last);
    expect(find.text('1 workout'), findsOneWidget);
    await _tap(tester, find.text('1 workout'));
    await _tap(tester, find.text('List'));
    expect(find.text('Push day'), findsOneWidget);

    await _close(tester);
  });

  testWidgets('what fails after the profile is still told', (tester) async {
    await _start(tester, now: now);
    await _run(tester, () => failWritesTo('WorkoutTemplate'));
    await _firstStart(tester);

    expect(find.byType(AppShell), findsOneWidget);
    expect(find.text("Couldn't add the workouts"), findsOneWidget);
    await tester.pump(const Duration(seconds: 10));
    await _close(tester);
  });

  group('data of version 18', () {
    late Directory folder;
    late File picture;

    setUp(() {
      folder = Directory.systemTemp.createTempSync('zenith_v18');
      picture = File('${folder.path}/carry.png')..writeAsStringSync('png');
    });
    tearDown(() => folder.deleteSync(recursive: true));

    testWidgets('of an existing user is all there at the start', (
      tester,
    ) async {
      final live = await _run(tester, () => DatabaseHelper().databasePath);
      await _oldData(tester, live, picture.path);

      await _start(tester, now: now);

      expect(find.byType(FirstStartPage), findsNothing);
      await _expectOldData(tester, picture.path);
      await _close(tester);
    });

    testWidgets('without a profile is kept through the first start', (
      tester,
    ) async {
      final live = await _run(tester, () => DatabaseHelper().databasePath);
      await _run(
        tester,
        () => createVersion18(live, (db) async {
          await _fill(db, picture.path);
          await db.delete('WeightEntry');
          await db.delete('UserData');
        }),
      );
      await _start(tester, now: now);

      await _firstStart(tester);

      final stores = _stores(tester, AppShell);
      expect(stores.history.workouts.single.name, 'Old push');
      expect(stores.plans.folders.single.name, 'Travel');
      expect(
        stores.plans.plans.map((plan) => plan.name),
        unorderedEquals(['Hotel', 'Loose', 'Push day', 'Pull day', 'Leg day']),
      );
      expect(stores.exercises.byId('custom-carry')!.name, 'Carry');
      await _close(tester);
    });

    testWidgets('restored without a profile is kept through the first start', (
      tester,
    ) async {
      final backup = '${folder.path}/old.db';
      await tester.runAsync(
        () => createVersion18(backup, (db) async {
          await _fill(db, picture.path);
          await db.delete('UserData');
        }),
      );
      await _start(tester, now: now, backupService: _backupFrom(backup));

      await tester.tap(find.text('Restore a backup'));
      // The note goes again after a few seconds, so this waits in small steps.
      final note = find.text('Backup restored. Now set up your profile.');
      for (var round = 0; round < 400 && note.evaluate().isEmpty; round++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 15)),
        );
        await tester.pump(const Duration(milliseconds: 5));
      }

      expect(note, findsOneWidget);
      expect(find.byType(FirstStartPage), findsOneWidget);
      await _until(
        tester,
        () => !tester.any(note),
        reason: 'the note did not go',
      );
      await _firstStart(tester);

      final stores = _stores(tester, AppShell);
      expect(stores.history.workouts.single.name, 'Old push');
      expect(stores.plans.folders.single.name, 'Travel');
      expect(
        stores.plans.plans.map((plan) => plan.name),
        unorderedEquals(['Hotel', 'Loose', 'Push day', 'Pull day', 'Leg day']),
      );
      // The two of the backup and the one of the first start.
      expect(
        [
          for (final entry
              in stores.insights.bodyWeight(Timeframe.months6).entries)
            entry.kg,
        ],
        [80, 79, 78.4],
      );
      await _close(tester);
    });

    testWidgets('restored in the profile shows on the open pages', (
      tester,
    ) async {
      final backup = '${folder.path}/old.db';
      await _oldData(tester, backup, picture.path);
      await _start(tester, now: now, backupService: _backupFrom(backup));
      await _firstStart(tester);

      await _tap(tester, find.bySemanticsLabel('Profile and settings'));
      await _tap(tester, find.text('Restore a backup'));
      await _until(
        tester,
        () => tester.any(find.text('1 workout comes back')),
        reason: 'the backup was not compared',
      );
      await _tap(tester, find.text('Replace everything instead'));
      await _tap(tester, find.text('Replace everything'));
      await _until(
        tester,
        () => tester.any(find.text('Sam')),
        reason: 'the backup was not restored',
      );
      expect(find.text('lb'), findsOneWidget);
      await _tap(tester, find.bySemanticsLabel('Back'));
      await _expectOldData(tester, picture.path);
      await _close(tester);
    });

    testWidgets('restored on the first page skips the first start', (
      tester,
    ) async {
      final backup = '${folder.path}/old.db';
      await _oldData(tester, backup, picture.path);
      await _start(tester, now: now, backupService: _backupFrom(backup));

      await _tap(tester, find.text('Restore a backup'));
      await _until(
        tester,
        () => tester.any(find.byType(AppShell)),
        reason: 'the backup was not restored',
      );

      expect(find.byType(FirstStartPage), findsNothing);
      await _expectOldData(tester, picture.path);
      await _close(tester);
    });
  });
}

/// A user of the old app: a profile with body weight, folders in folders, an
/// own exercise and a workout of yesterday.
Future<void> _fill(Database db, String picture) async {
  // Every database of that version holds the whole exercise list.
  await BundledExercises.sync(db);
  await db.insert('Exercise', {
    'slug': 'custom-carry',
    'name': 'Carry',
    'primaryMuscleGroup': 'Abs',
    'equipment': 'Barbell',
    'isCustom': 1,
    'image': picture,
  });
  await db.insert('UserData', {
    'id': 'sam',
    'name': 'Sam',
    'birthdate': '1990-01-01T00:00:00.000',
    'units': 'imperial',
    'createdAt': '2024-01-01T00:00:00.000',
  });
  for (final (id, day, value) in [
    ('a', '2026-12-01', 80.0),
    ('b', '2026-12-21', 79.0),
  ]) {
    await db.insert('WeightEntry', {
      'id': id,
      'userDataId': 'sam',
      'timestamp': '${day}T08:00:00.000',
      'value': value,
    });
  }
  for (final (id, name, parent, depth) in [
    ('travel', 'Travel', null, 0),
    ('inner', 'Inner', 'travel', 1),
  ]) {
    await db.insert('WorkoutFolder', {
      'id': id,
      'name': name,
      'parentFolderId': parent,
      'depth': depth,
      'orderIndex': 0,
    });
  }
  for (final (id, name, folder) in [
    ('hotel', 'Hotel', 'inner'),
    ('loose', 'Loose', null),
  ]) {
    await db.insert('WorkoutTemplate', {
      'id': id,
      'name': name,
      'folderId': folder,
      'orderIndex': 0,
    });
  }
  await db.insert('Workout', {
    'id': 'old',
    'name': 'Old push',
    'status': 2,
    'startedAt': '2026-12-21T17:00:00.000',
    'completedAt': '2026-12-21T18:00:00.000',
  });
  await db.insert('WorkoutExercise', {
    'id': 'old-bench',
    'workoutId': 'old',
    'exerciseSlug': 'bench-press',
    'orderIndex': 0,
  });
  await db.insert('WorkoutSet', {
    'id': 'old-set',
    'workoutExerciseId': 'old-bench',
    'setIndex': 0,
    'actualReps': 8,
    'actualWeight': 60.0,
    'isCompleted': 1,
  });
}
