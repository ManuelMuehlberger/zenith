import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/app/app_shell.dart';
import 'package:zenith/app/routes.dart';
import 'package:zenith/data/health_memory.dart';
import 'package:zenith/data/real_stores.dart';
import 'package:zenith/dev/debug_data.dart';
import 'package:zenith/domain/plan.dart';
import 'package:zenith/domain/profile.dart';
import 'package:zenith/features/history/history_page.dart';
import 'package:zenith/services/app_startup_service.dart';
import 'package:zenith/services/database_helper.dart';
import 'package:zenith/services/database_safety.dart';
import 'package:zenith/services/workout_session_service.dart';

import '../helpers/redesign_checks.dart';
import '../helpers/test_database.dart';

final _now = DateTime(2026, 12, 24, 18);

Future<RealStores> _open() async {
  await WorkoutSessionService.instance.clearActiveSession();
  final stores = realStores(
    now: () => _now,
    debug: (reload) => DebugData(reload: reload, now: () => _now),
  );
  addTearDown(stores.dispose);
  await stores.load();
  return stores;
}

Future<List<Map<String, Object?>>> _rows(String table) async =>
    (await DatabaseHelper().database).query(table, orderBy: 'rowid');

Future<File> _database() async => File(await DatabaseHelper().databasePath);

void main() {
  useTestDatabase();

  test('adds two years that the stores show at once', () async {
    final stores = await _open();
    await stores.profile.save(const Profile(name: 'Alex'));
    var told = 0;
    stores.history.addListener(() => told++);
    final watch = Stopwatch()..start();

    await stores.debug!.generateHistory();

    watch.stop();
    final workouts = stores.history.workouts;
    printOnFailure('${watch.elapsed}');
    // ignore: avoid_print
    print(
      'generated in ${watch.elapsedMilliseconds} ms: ${workouts.length} '
      'workouts, ${await countRows('WorkoutSet')} sets, '
      '${await countRows('WeightEntry')} weights, '
      '${await countRows('WorkoutAchievement')} achievements, '
      '${await (await _database()).length()} bytes',
    );
    expect(told, greaterThan(0));
    expect(workouts.length, greaterThan(290));
    expect(workouts.first.startedAt.isBefore(DateTime(2026, 12, 24)), isTrue);
    expect(stores.plans.plans, hasLength(5));
    expect(stores.plans.folders.single.name, 'Push pull legs');
    expect(stores.profile.profile, isNotNull);
    expect(await countRows('WorkoutAchievement'), greaterThan(10));
    expect(await countRows('WeightEntry'), greaterThan(100));
    expect(stores.insights.achievements(), isNotNull);
  });

  test('changes nothing that was there', () async {
    final stores = await _open();
    await stores.profile.save(const Profile(name: 'Alex', weeklyGoal: 5));
    await stores.profile.saveBodyWeight(70);
    final folder = await stores.plans.createFolder('Mine');
    await stores.plans.savePlan(
      WorkoutPlan(
        id: 'mine',
        name: 'Own',
        style: stores.plans.draftPlan().style,
        color: stores.plans.draftPlan().color,
        folderId: folder.id,
        exercises: [stores.plans.plannedFor(stores.exercises.byId('squat')!)],
      ),
    );
    const tables = [
      'UserData',
      'WeightEntry',
      'WorkoutFolder',
      'WorkoutTemplate',
      'WorkoutExercise',
      'WorkoutSet',
    ];
    final before = {for (final table in tables) table: await _rows(table)};

    await stores.debug!.generateHistory();

    for (final table in tables) {
      final after = await _rows(table);
      expect(after.take(before[table]!.length), before[table], reason: table);
    }
    expect(stores.plans.plans.map((plan) => plan.id), contains('mine'));
  });

  test('clearing leaves nothing that could come back', () async {
    final stores = await _open();
    await stores.profile.save(const Profile(name: 'Alex'));
    await stores.debug!.generateHistory();
    final unsaved = await DatabaseHelper().database;
    await unsaved.insert('PlanDraft', {
      'planId': 'p',
      'content': '{}',
      'changedAt': _now.toIso8601String(),
    });
    await DatabaseHelper().close();
    final files = DatabaseFiles((await _database()).path);
    // What a start keeps, and what a cut off restore leaves.
    await files.protect();
    File(files.backup).writeAsBytesSync([1]);
    File(files.marker).writeAsStringSync('');
    final documents = File(files.path).parent.path;
    final pictures = Directory('$documents/exercise_pictures')
      ..createSync(recursive: true);
    File('${pictures.path}/own.jpg').writeAsBytesSync([1]);
    expect(File(files.lastGood).existsSync(), isTrue);
    await HealthMemory(since: _now).save();
    await stores.phone!.noteBackup();

    await stores.debug!.clearAll();

    expect(stores.profile.profile, isNull);
    expect(stores.history.workouts, isEmpty);
    expect(stores.plans.plans, isEmpty);
    expect(await _rows('PlanDraft'), isEmpty);
    expect(stores.exercises.all, hasLength(310));
    expect(File(files.lastGood).existsSync(), isFalse);
    expect(await files.hasLeftovers, isFalse);
    expect(pictures.existsSync(), isFalse);
    expect(await HealthMemory.read(), isNull);
    expect(stores.phone!.lastBackup, isNull);
    // The next start must not bring it back.
    await AppStartupService().prepareData();
    await stores.load();
    expect(stores.profile.profile, isNull);
    expect(await countRows('Workout'), 0);
  });

  test('does not clear while a workout runs', () async {
    final stores = await _open();
    await stores.profile.save(const Profile(name: 'Alex'));
    await stores.session.startEmpty();

    await expectLater(stores.debug!.clearAll(), throwsStateError);

    expect(await countRows('UserData'), 1);
    await stores.session.discard();
  });

  testWidgets('the pages open on the data', (tester) async {
    final stores = (await tester.runAsync(() async {
      final stores = await _open();
      await stores.profile.save(const Profile(name: 'Alex'));
      await stores.debug!.generateHistory();
      return stores;
    }))!;
    await tester.runAsync(loadZenithFonts);
    await pumpZ(tester, const AppShell(), stores: stores);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    for (final tab in ['Workouts', 'Insights', 'Home']) {
      await tester.tap(find.bySemanticsLabel(tab).last);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: tab);
    }
    final context = tester.element(find.byType(AppShell));
    Routes.history(context).ignore();
    await tester.pumpAndSettle();
    expect(find.byType(HistoryPage), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
