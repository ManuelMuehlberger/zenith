import 'package:zenith/domain/muscle.dart';
import 'package:zenith/domain/exercise.dart';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/services/database_helper.dart';
import 'package:zenith/domain/cover.dart';
import 'package:zenith/domain/plan.dart';
import 'package:zenith/domain/profile.dart';
import 'package:zenith/domain/session.dart';

import '../helpers/cover_picture.dart';
import '../helpers/test_database.dart';
import 'store_fixtures.dart';

void main() {
  useTestDatabase();

  test('a draft is stored only when it is saved', () async {
    final stores = await openStores();

    final draft = stores.plans.draftPlan();

    expect(await countRows('WorkoutTemplate'), 0);
    await stores.plans.savePlan(draft);
    final saved = (await restart()).plans.plans.single;
    expect((saved.id, saved.name), (draft.id, 'Workout'));
    expect((saved.style, saved.color), (draft.style, draft.color));
    expect(stores.plans.draftPlan().style, CoverStyle.horizon);
    expect(stores.plans.draftPlan().color, CoverColor.peach);
  });

  test(
    'new exercises take the rest, the reps and the last best weight',
    () async {
      final stores = await openStores();
      await saveProfile(
        stores,
        profile: const Profile(name: 'Alex', restSeconds: 90),
      );
      final bench = bundled(stores, 'bench-press');
      expect(stores.plans.plannedFor(bench).sets.first.kg, 0);
      final plan = await savedPlan(stores, 'Push');
      await finishWorkout(stores, plan, kg: 62.5);

      final planned = stores.plans.plannedFor(bench);
      final ride = stores.plans.plannedFor(bundled(stores, 'stationary-bike'));

      expect(planned.restSeconds, 90);
      // The one set of 8 that was logged.
      expect([for (final set in planned.sets) set.reps], [8]);
      expect(planned.sets.first.kg, 62.5);
      expect((ride.sets.single.seconds, ride.sets.single.level), (600, 5));
    },
  );

  test('a duplicate follows its original with all its sets', () async {
    final stores = await openStores();
    final first = await savedPlan(stores, 'Push day');
    await savedPlan(stores, 'Pull day');

    final copy = await stores.plans.duplicatePlan(first.id);

    expect(copy.name, 'Push day copy');
    expect((copy.style, copy.color), (first.style, first.color));
    expect(copy.exercises.single.sets, hasLength(3));
    expect(copy.exercises.single.id, isNot(first.exercises.single.id));
    expect(stores.plans.plans.map((p) => p.name), [
      'Push day',
      'Push day copy',
      'Pull day',
    ]);
  });

  test('a deleted plan comes back exactly as it was', () async {
    final stores = await openStores();
    final folder = await stores.plans.createFolder('Travel');
    await savedPlan(stores, 'A', folderId: folder.id);
    final plan = await savedPlan(stores, 'B', folderId: folder.id);
    await savedPlan(stores, 'C', folderId: folder.id);
    final before = await allRows();

    final undo = await stores.plans.deletePlan(plan.id);

    expect(stores.plans.plans.map((p) => p.name), ['A', 'C']);
    await undo();
    await undo();
    expect(await allRows(), before);
    expect(stores.plans.plans.map((p) => p.name), ['A', 'B', 'C']);
  });

  test('a plan restored after its folder was removed has none', () async {
    final stores = await openStores();
    final folder = await stores.plans.createFolder('Travel');
    final plan = await savedPlan(stores, 'A', folderId: folder.id);
    final undo = await stores.plans.deletePlan(plan.id);
    await stores.plans.removeFolder(folder.id);

    await undo();

    expect(stores.plans.plans.single.folderId, isNull);
  });

  test('removing a folder keeps its workouts and can be undone', () async {
    final stores = await openStores();
    final folder = await stores.plans.createFolder('Travel');
    await stores.plans.createFolder('Short days');
    await savedPlan(stores, 'Loose');
    await savedPlan(stores, 'A', folderId: folder.id);
    await savedPlan(stores, 'B', folderId: folder.id);
    await stores.plans.renameFolder(folder.id, 'Away');
    final before = await allRows();

    final undo = await stores.plans.removeFolder(folder.id);

    expect(stores.plans.folders.map((f) => f.name), ['Short days']);
    expect(stores.plans.plans.map((p) => p.name), ['Loose', 'A', 'B']);
    expect(stores.plans.plans.map((p) => p.folderId), everyElement(isNull));

    await undo();

    expect(await allRows(), before);
    expect(stores.plans.folders.map((f) => f.name), ['Away', 'Short days']);
    expect(stores.plans.plans.map((p) => p.folderId), [
      null,
      folder.id,
      folder.id,
    ]);
  });

  List<String> names(List<WorkoutPlan> plans, [String? folderId]) => [
    for (final plan in plans)
      if (plan.folderId == folderId) plan.name,
  ];

  test('a plan goes to any place, in and out of folders', () async {
    final stores = await openStores();
    final folder = await stores.plans.createFolder('Travel');
    final ids = <String, String>{};
    for (final name in ['A', 'B', 'C']) {
      ids[name] = (await savedPlan(stores, name)).id;
    }
    for (final name in ['X', 'Y']) {
      final plan = await savedPlan(stores, name, folderId: folder.id);
      ids[name] = plan.id;
    }
    final before = await allRows();

    var undo = await stores.plans.movePlan(ids['C']!, before: ids['A']);
    expect(names(stores.plans.plans), ['C', 'A', 'B']);
    await undo();
    expect(await allRows(), before);

    undo = await stores.plans.movePlan(
      ids['A']!,
      folderId: folder.id,
      before: ids['Y'],
    );
    expect(names(stores.plans.plans), ['B', 'C']);
    expect(names(stores.plans.plans, folder.id), ['X', 'A', 'Y']);
    expect(names((await restart()).plans.plans, folder.id), ['X', 'A', 'Y']);
    await undo();
    expect(await allRows(), before);

    undo = await stores.plans.movePlan(ids['X']!);
    expect(names(stores.plans.plans), ['A', 'B', 'C', 'X']);
    await undo();
    expect(await allRows(), before);
  });

  test('a move is undone after its folder was removed', () async {
    final stores = await openStores();
    final folder = await stores.plans.createFolder('Travel');
    final plan = await savedPlan(stores, 'A', folderId: folder.id);
    final undo = await stores.plans.movePlan(plan.id);
    await stores.plans.removeFolder(folder.id);

    await undo();

    expect(stores.plans.plans.single.folderId, isNull);
    // One to a folder that is not there goes outside of folders.
    await stores.plans.movePlan(plan.id, folderId: folder.id);
    expect(stores.plans.plans.single.folderId, isNull);
  });

  test('folders change places and back', () async {
    final stores = await openStores();
    final ids = [
      for (final name in ['A', 'B', 'C'])
        (await stores.plans.createFolder(name)).id,
    ];
    final before = await allRows();
    List<String> shown() => [for (final f in stores.plans.folders) f.name];

    final undo = await stores.plans.moveFolder(ids[2], before: ids[0]);
    expect(shown(), ['C', 'A', 'B']);
    await undo();
    expect(await allRows(), before);

    await stores.plans.moveFolder(ids[0]);
    expect(shown(), ['B', 'C', 'A']);
    expect((await restart()).plans.folders.map((f) => f.name), ['B', 'C', 'A']);
    // A new one still goes to the end.
    await stores.plans.createFolder('D');
    expect(shown(), ['B', 'C', 'A', 'D']);
  });

  test('a refused move leaves everything as before', () async {
    final stores = await openStores();
    final folder = await stores.plans.createFolder('Travel');
    final plan = await savedPlan(stores, 'A');
    await savedPlan(stores, 'B');
    final before = await allRows();
    await failWritesTo('WorkoutTemplate', operation: 'UPDATE');

    await expectLater(
      stores.plans.movePlan(plan.id, folderId: folder.id),
      throwsException,
    );
    expect(await allRows(), before);
    expect(names(stores.plans.plans), ['A', 'B']);
  });

  test('a moved plan goes to the end of its folder', () async {
    final stores = await openStores();
    final folder = await stores.plans.createFolder('Travel');
    await savedPlan(stores, 'A', folderId: folder.id);
    final plan = await savedPlan(stores, 'B');

    await stores.plans.savePlan(
      WorkoutPlan(
        id: plan.id,
        name: plan.name,
        style: plan.style,
        color: plan.color,
        exercises: plan.exercises,
        folderId: folder.id,
      ),
    );

    expect(stores.plans.plans.map((p) => p.name), ['A', 'B']);
    expect(stores.plans.plans.last.folderId, folder.id);
  });

  test('ready-made workouts are added together, without weight', () async {
    final stores = await openStores();

    await stores.plans.addStarter(StarterPlan.pushPullLegs);

    final plans = stores.plans.plans;
    expect(plans.map((p) => p.name), ['Push day', 'Pull day', 'Leg day']);
    expect(
      plans.map((p) => p.style),
      CoverStyle.values.isEmpty
          ? []
          : [CoverStyle.mosaic, CoverStyle.horizon, CoverStyle.rings],
    );
    expect(plans.first.exercises.first.sets, hasLength(4));
    expect(plans.first.exercises.first.sets.first.kg, 0);
  });

  test('last done follows the history', () async {
    final stores = await openStores();
    final plan = await savedPlan(stores, 'Push');
    final older = DateTime(2026, 12, 1, 8);
    await writeWorkout(stores, 'a', older, templateId: plan.id);
    await writeWorkout(stores, 'b', DateTime(2026, 12, 8), templateId: plan.id);

    final undo = await stores.history.delete('b');

    expect(stores.plans.plans.single.lastDone, older);
    await undo();
    expect(stores.plans.plans.single.lastDone, DateTime(2026, 12, 8));
  });

  test('a refused write leaves plans and folders as before', () async {
    final stores = await openStores();
    final folder = await stores.plans.createFolder('Travel');
    final plan = await savedPlan(stores, 'A', folderId: folder.id);
    final before = await allRows();
    await failWritesTo('WorkoutSet');
    await failWritesTo('WorkoutFolder', operation: 'DELETE');

    await expectLater(savedPlan(stores, 'B'), throwsException);
    await expectLater(
      stores.plans.addStarter(StarterPlan.fullBody),
      throwsException,
    );
    await expectLater(stores.plans.duplicatePlan(plan.id), throwsException);
    await expectLater(stores.plans.removeFolder(folder.id), throwsException);

    expect(await allRows(), before);
    expect(stores.plans.plans.single.folderId, folder.id);
    expect(stores.plans.folders, hasLength(1));
  });

  WorkoutPlan pictured(WorkoutPlan plan, String? image) => WorkoutPlan(
    id: plan.id,
    name: plan.name,
    style: plan.style,
    color: plan.color,
    coverImage: image,
    exercises: plan.exercises,
  );

  test('an own cover picture is kept, copied and taken away', () async {
    final stores = await openStores();
    final plan = await savedPlan(stores, 'Push');
    final picked = '${stores.plans.coverFolder}-picked.bmp';
    writeCoverPicture(picked);
    addTearDown(File(picked).deleteSync);

    final name = await stores.plans.keepCoverPicture(picked);
    await stores.plans.savePlan(pictured(plan, name));

    expect(name, startsWith('cover_'));
    expect(File('${stores.plans.coverFolder}/$name').existsSync(), isTrue);
    expect((await restart()).plans.plans.single.coverImage, name);
    final copy = await stores.plans.duplicatePlan(plan.id);
    expect(copy.coverImage, name);

    await stores.plans.savePlan(pictured(plan, null));
    final plans = (await restart()).plans.plans;
    expect(plans.map((p) => p.coverImage), [null, name]);
  });

  test('a past workout keeps the picture it was done with', () async {
    final stores = await openStores();
    final plan = await savedPlan(stores, 'Push');
    await stores.plans.savePlan(pictured(plan, 'cover_first.jpg'));
    await stores.session.start(stores.plans.plans.single);
    expect(stores.session.current!.coverImage, 'cover_first.jpg');
    final running = stores.session.current!.exercises.first;
    await stores.session.logSet(running.id, running.sets.first.planned);
    await stores.session.finish(const FinishDetails(minutes: 30));

    await stores.plans.savePlan(pictured(plan, 'cover_second.jpg'));
    await stores.plans.deletePlan(plan.id);

    final past = (await restart()).history.workouts.single;
    expect(past.coverImage, 'cover_first.jpg');
  });

  /// What an earlier version stored while the workout page was changed.
  Future<void> leftUnsaved(
    String planId, {
    String name = 'Heavy push',
    String exercises = '[]',
  }) async {
    final db = await DatabaseHelper().database;
    await db.insert('PlanDraft', {
      'planId': planId,
      'content':
          '{"id":"$planId","name":"$name","style":"rings","color":"night",'
          '"coverImage":null,"folderId":null,"exercises":$exercises}',
      'changedAt': DateTime(2026).toIso8601String(),
    });
  }

  test('unsaved changes go into their workout and can be undone', () async {
    final stores = await openStores();
    final plan = await savedPlan(stores, 'Push');
    final folder = await stores.plans.createFolder('Gym');
    await stores.plans.savePlan(
      WorkoutPlan(
        id: plan.id,
        name: plan.name,
        style: plan.style,
        color: plan.color,
        exercises: plan.exercises,
        folderId: folder.id,
      ),
    );
    await leftUnsaved(plan.id);

    final taken = (await stores.plans.storeUnsaved())!;

    expect((taken.name, taken.isNew), ('Heavy push', false));
    var now = stores.plans.plans.single;
    expect((now.name, now.folderId), ('Heavy push', folder.id));
    expect(now.exercises, isEmpty);
    expect(await countRows('PlanDraft'), 0);
    expect(await stores.plans.storeUnsaved(), isNull);

    await taken.undo();
    now = (await restart()).plans.plans.single;
    expect((now.name, now.style), ('Push', plan.style));
    expect(now.exercises.single.sets, hasLength(3));
  });

  test('an unsaved new workout is stored, an empty one is not', () async {
    final stores = await openStores();
    await leftUnsaved('new');

    final taken = (await stores.plans.storeUnsaved())!;

    expect(taken.isNew, isTrue);
    expect(stores.plans.plans.single.name, 'Heavy push');
    await taken.undo();
    expect(stores.plans.plans, isEmpty);

    await leftUnsaved('empty', name: '');
    expect(await stores.plans.storeUnsaved(), isNull);
    expect(stores.plans.plans, isEmpty);
    expect(await countRows('PlanDraft'), 0);
  });

  test('unsaved changes that cannot be read are left alone', () async {
    final stores = await openStores();
    final db = await DatabaseHelper().database;
    await db.insert('PlanDraft', {
      'planId': 'p',
      'content': 'not json',
      'changedAt': DateTime(2026).toIso8601String(),
    });

    expect(await stores.plans.storeUnsaved(), isNull);
    expect(await countRows('PlanDraft'), 1);
  });

  test('a workout is put back where and as it was', () async {
    final stores = await openStores();
    final first = await savedPlan(stores, 'Push');
    await savedPlan(stores, 'Pull');
    final back = stores.plans.restorerOf(first.id)!;
    final folder = await stores.plans.createFolder('Gym');
    await stores.plans.savePlan(
      WorkoutPlan(
        id: first.id,
        name: 'Moved',
        style: first.style,
        color: first.color,
        folderId: folder.id,
      ),
    );

    await back();

    final plans = (await restart()).plans.plans;
    expect([for (final plan in plans) plan.name], ['Push', 'Pull']);
    expect(plans.first.folderId, isNull);
    expect(plans.first.exercises.single.sets, hasLength(3));
    expect(stores.plans.restorerOf('gone'), isNull);
  });

  test('a deleted exercise is gone from the plans at once', () async {
    final stores = await openStores();
    final own = await stores.exercises.create(
      const OwnExerciseDraft(name: 'Sled', main: Muscle.quads),
    );
    final plan = await savedPlan(stores, 'Legs', slugs: [own.id, 'squat']);
    List<String> planned() => [
      for (final each in stores.plans.plans.single.exercises) each.exercise.id,
    ];

    final undo = await stores.exercises.delete(own.id);
    expect(planned(), ['squat']);
    expect(stores.plans.plans.single.id, plan.id);
    expect(stores.exercises.deleted.single.name, 'Sled');

    await undo();
    expect(planned(), [own.id, 'squat']);
    expect(stores.exercises.deleted, isEmpty);
  });
}
