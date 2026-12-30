import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/exercise.dart';
import 'package:zenith/domain/weight_way.dart';
import 'package:zenith/domain/set_kind.dart';
import 'package:zenith/domain/plan.dart';
import 'package:zenith/data/real_stores.dart';
import 'package:zenith/domain/insights.dart';
import 'package:zenith/domain/muscle.dart';
import 'package:zenith/services/exercise_switch_service.dart';
import 'package:zenith/services/database_helper.dart';

import '../helpers/test_database.dart';
import 'store_fixtures.dart';

const _draft = OwnExerciseDraft(
  name: ' Zercher carry ',
  main: Muscle.core,
  helpers: [Muscle.back],
  equipment: Equipment.barbell,
  note: 'Slow.\n\nBrace.',
);

void main() {
  useTestDatabase();

  test('all bundled exercises are there, most used first', () async {
    final stores = await openStores();
    expect(stores.exercises.all, hasLength(310));
    final names = [for (final e in stores.exercises.all) e.name];
    expect(names, [...names]..sort());

    await writeWorkout(
      stores,
      'a',
      DateTime(2026, 12, 1),
      exercises: [
        exerciseWith([done(8, 60)], slug: 'squat', workoutId: 'a'),
      ],
    );

    expect(stores.exercises.all.first.id, 'squat');
  });

  test('the closest ones learn from habits and switches', () async {
    final stores = await openStores();
    final switches = ExerciseSwitchService.instance;
    String first() => stores.exercises.closestTo('bench-press').first.id;
    expect(first(), isNot('squat'));

    for (final workout in ['a', 'b', 'c']) {
      await switches.record(
        workoutId: workout,
        from: 'bench-press',
        to: 'squat',
        at: testTime,
      );
    }

    expect(first(), 'squat');
    // Also after the next start.
    expect(
      (await restart()).exercises.closestTo('bench-press').first.id,
      'squat',
    );
  });

  test('searches, filters and ranks what comes close', () async {
    final stores = await openStores();
    final found = stores.exercises.search(
      'sqaut',
      equipment: Equipment.barbell,
      muscle: Muscle.quads,
    );

    expect(found.map((e) => e.id), contains('squat'));
    expect(
      stores.exercises.search('', cardioOnly: true).map((e) => e.kind),
      everyElement(ExerciseKind.cardio),
    );
    final closest = stores.exercises.closestTo('bench-press');
    expect(closest, hasLength(stores.exercises.all.length - 1));
    expect(closest.take(5).map((e) => e.main), everyElement(Muscle.chest));
    expect(stores.exercises.closestTo('missing'), isEmpty);
    expect(stores.exercises.isNameTaken(' bench PRESS '), isTrue);
    expect(stores.exercises.byId('missing'), isNull);
  });

  test('an own exercise is created and changed', () async {
    final stores = await openStores();

    final created = await stores.exercises.create(_draft);

    final loaded = (await restart()).exercises.byId(created.id)!;
    expect((loaded.name, loaded.isOwn), ('Zercher carry', true));
    expect((loaded.main, loaded.equipment), (Muscle.core, Equipment.barbell));
    expect(loaded.helpers, [Muscle.back]);
    expect(loaded.note, _draft.note);

    await stores.exercises.update(
      created.id,
      const OwnExerciseDraft(name: 'Bike', kind: ExerciseKind.cardio),
    );

    final changed = stores.exercises.byId(created.id)!;
    expect(
      (changed.name, changed.kind, changed.main),
      ('Bike', ExerciseKind.cardio, null),
    );
    expect(stores.exercises.isNameTaken('Zercher carry'), isFalse);
  });

  test('only own exercises can be changed or deleted', () async {
    final stores = await openStores();

    await expectLater(stores.exercises.delete('squat'), throwsArgumentError);
    await expectLater(
      stores.exercises.update('missing', _draft),
      throwsArgumentError,
    );
  });

  test('a deleted exercise stays in history and can come back', () async {
    final stores = await openStores();
    final own = await stores.exercises.create(_draft);
    await writeWorkout(
      stores,
      'a',
      DateTime(2026, 12, 1),
      exercises: [
        exerciseWith([done(8, 60)], slug: own.id, workoutId: 'a'),
      ],
    );

    final undo = await stores.exercises.delete(own.id);

    expect(stores.exercises.byId(own.id), isNull);
    expect(stores.exercises.all, hasLength(310));
    final past = stores.history.workouts.single.exercises.single.exercise;
    expect((past.name, past.main), ('Zercher carry', Muscle.core));
    expect(past.helpers, [Muscle.back]);
    expect(
      stores.insights.exercise(own.id, Timeframe.days7).exercise.name,
      'Zercher carry',
    );

    await undo();

    expect(stores.exercises.byId(own.id)!.name, 'Zercher carry');
  });

  test('a refused write changes nothing', () async {
    final stores = await openStores();
    final own = await stores.exercises.create(_draft);
    await failWritesTo('Exercise', operation: 'UPDATE');

    await expectLater(stores.exercises.delete(own.id), throwsException);

    expect(stores.exercises.byId(own.id), isNotNull);
  });

  test('an own picture is kept, replaced, and removed for good', () async {
    final temp = Directory.systemTemp.createTempSync('zenith_picked');
    addTearDown(() => temp.deleteSync(recursive: true));
    String picked(String name) =>
        (File('${temp.path}/$name')..writeAsStringSync(name)).path;
    OwnExerciseDraft draft(String? image) => OwnExerciseDraft(
      name: 'Carry',
      main: Muscle.core,
      equipment: Equipment.barbell,
      imagePath: image,
    );
    Future<String> stored() async {
      final db = await DatabaseHelper().database;
      final rows = await db.query('Exercise', where: 'isCustom = 1');
      return rows.single['image']! as String;
    }

    final stores = await openStores();
    final created = await stores.exercises.create(draft(picked('a.png')));
    final first = await stored();
    expect(first, isNot(contains('/')));
    final firstFile = File(created.imagePath!);
    expect(firstFile.readAsStringSync(), 'a.png');

    // Saving the form again keeps what is stored.
    await stores.exercises.update(created.id, draft(created.imagePath));
    expect(await stored(), first);

    await stores.exercises.update(created.id, draft(picked('b.png')));
    final second = File(stores.exercises.byId(created.id)!.imagePath!);
    expect(second.readAsStringSync(), 'b.png');
    expect(firstFile.existsSync(), isFalse);

    // It can be brought back, so the file stays.
    final undo = await stores.exercises.delete(created.id);
    expect(second.existsSync(), isTrue);
    await undo();
    await restart();
    expect(second.existsSync(), isTrue);
    await stores.exercises.delete(created.id);
    final next = await restart();
    expect(second.existsSync(), isTrue);
    await next.exercises.bringBack(created.id);
    expect(next.exercises.byId(created.id)!.imagePath, second.path);
  });

  test('an exercise is put back with the picture it had', () async {
    final temp = Directory.systemTemp.createTempSync('zenith_back');
    addTearDown(() => temp.deleteSync(recursive: true));
    String picked(String name) =>
        (File('${temp.path}/$name')..writeAsStringSync(name)).path;
    OwnExerciseDraft draft(String name, String image) => OwnExerciseDraft(
      name: name,
      main: Muscle.core,
      equipment: Equipment.barbell,
      note: 'Note of $name',
      imagePath: image,
    );
    final stores = await openStores();
    final created = await stores.exercises.create(
      draft('Carry', picked('a.png')),
    );
    final back = stores.exercises.restorerOf(created.id);
    await stores.exercises.update(created.id, draft('Walk', picked('b.png')));
    final second = File(stores.exercises.byId(created.id)!.imagePath!);

    await back();

    await restart();
    final now = stores.exercises.byId(created.id)!;
    expect((now.name, now.note), ('Carry', 'Note of Carry'));
    expect(File(now.imagePath!).readAsStringSync(), 'a.png');
    expect(second.existsSync(), isFalse);
  });

  test('an older picture stays until it is removed in the form', () async {
    final temp = Directory.systemTemp.createTempSync('zenith_old');
    addTearDown(() => temp.deleteSync(recursive: true));
    final old = File('${temp.path}/old.png')..writeAsStringSync('old');
    final stored = '["/gone.png", "${old.path}"]';
    final stores = await openStores();
    final created = await stores.exercises.create(
      const OwnExerciseDraft(
        name: 'Carry',
        main: Muscle.core,
        equipment: Equipment.barbell,
      ),
    );
    final db = await DatabaseHelper().database;
    await db.update('Exercise', {'image': stored}, where: 'isCustom = 1');
    await stores.load();
    Future<String> image() async =>
        (await db.query('Exercise', where: 'isCustom = 1')).single['image']!
            as String;
    OwnExerciseDraft draft(String? path) => OwnExerciseDraft(
      name: 'Carry',
      main: Muscle.core,
      equipment: Equipment.barbell,
      imagePath: path,
    );

    expect(stores.exercises.byId(created.id)!.imagePath, old.path);
    await stores.exercises.update(created.id, draft(old.path));
    expect(await image(), stored);

    await stores.exercises.update(created.id, draft(null));
    expect(await image(), '');
    expect(old.existsSync(), isTrue);
  });

  test('a copy that fails changes nothing', () async {
    final stores = await openStores();

    await expectLater(
      stores.exercises.create(
        const OwnExerciseDraft(
          name: 'Carry',
          main: Muscle.core,
          equipment: Equipment.barbell,
          imagePath: '/nowhere/picked.png',
        ),
      ),
      throwsException,
    );
    expect(await countRows('Exercise', 'isCustom = 1'), 0);
  });

  test('the plates of a machine are switched and kept', () async {
    final stores = await openStores();
    expect(stores.exercises.byId('leg-press')!.loadsPlates, isTrue);

    await stores.exercises.setLoadsPlates('leg-press', false);
    await stores.exercises.setLoadsPlates('leg-extension', true);

    final later = await restart();
    expect(later.exercises.byId('leg-press')!.loadsPlates, isFalse);
    expect(later.exercises.byId('leg-extension')!.loadsPlates, isTrue);
  });

  /// Every row of every table with its place, as stored in the file.
  Future<Map<String, List<Map<String, Object?>>>> everyRow() async {
    final db = await DatabaseHelper().database;
    final tables = await db.rawQuery(
      "SELECT name FROM sqlite_master WHERE type = 'table' ORDER BY name",
    );
    return {
      for (final table in [for (final row in tables) row['name']! as String])
        table: await db.rawQuery(
          'SELECT rowid AS position, * FROM $table ORDER BY rowid',
        ),
    };
  }

  /// Push day and Leg day with [own] between two others, done once and
  /// running again.
  Future<void> used(RealStores stores, ExerciseInfo own) async {
    for (final name in ['Push day', 'Leg day']) {
      final plan = await savedPlan(
        stores,
        name,
        slugs: ['bench-press', 'squat'],
      );
      await stores.plans.savePlan(
        WorkoutPlan(
          id: plan.id,
          name: name,
          style: plan.style,
          color: plan.color,
          exercises: [
            plan.exercises.first,
            PlannedExercise(
              id: 'own in $name',
              exercise: own,
              restSeconds: 75,
              way: WeightWay.climbs,
              topReps: 12,
              sets: const [
                SetEntry.strength(reps: 8, kg: 20, kind: SetKind.warmUp),
                SetEntry.strength(reps: 10, kg: 62.5),
              ],
            ),
            plan.exercises.last,
          ],
        ),
      );
    }
    await finishWorkout(stores, stores.plans.plans.first);
    await stores.session.start(stores.plans.plans.first);
  }

  bool isOfOwn(Map<String, Object?> row, String own, Set<Object?> entries) =>
      entries.contains(row['workoutExerciseId']) || entries.contains(row['id']);

  test('a deleted one only leaves the plans, and Undo puts it back', () async {
    final stores = await openStores();
    final own = await stores.exercises.create(_draft);
    await used(stores, own);
    final before = await everyRow();
    final entries = {
      for (final row in before['WorkoutExercise']!)
        if (row['exerciseSlug'] == own.id && row['workoutTemplateId'] != null)
          row['id'],
    };
    expect(entries, hasLength(2));

    final undo = await stores.exercises.delete(own.id);

    final expected = {
      ...before,
      'Exercise': [
        for (final row in before['Exercise']!)
          row['slug'] == own.id ? {...row, 'isArchived': 1} : row,
      ],
      for (final table in ['WorkoutExercise', 'WorkoutSet'])
        table: [
          for (final row in before[table]!)
            if (!isOfOwn(row, own.id, entries)) row,
        ],
    };
    expect(await everyRow(), expected);
    expect(
      [
        for (final plan in stores.plans.plans)
          [for (final planned in plan.exercises) planned.exercise.id],
      ],
      [
        ['bench-press', 'squat'],
        ['bench-press', 'squat'],
      ],
    );
    // The running workout keeps it.
    expect([
      for (final e in stores.session.current!.exercises) e.exercise.name,
    ], contains('Zercher carry'));

    await undo();

    expect(await everyRow(), before);
    expect(stores.plans.plans.first.exercises[1].exercise.id, own.id);
  });
}
