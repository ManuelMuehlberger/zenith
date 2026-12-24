import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/services/dao/plan_draft_dao.dart';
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

  test('new exercises take the rest and the last best weight', () async {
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
    expect([for (final set in planned.sets) set.reps], [10, 10, 10]);
    expect(planned.sets.first.kg, 62.5);
    expect((ride.sets.single.seconds, ride.sets.single.level), (600, 5));
  });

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
    await stores.plans.keepUnsaved(pictured(plan, name));
    expect((await restart()).plans.unsaved!.coverImage, name);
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

  test('unsaved changes survive the end of the app, one at most', () async {
    final stores = await openStores();
    final first = await savedPlan(stores, 'Push');
    final second = stores.plans.draftPlan();
    var told = 0;
    stores.plans.addListener(() => told++);
    expect(stores.plans.unsaved, isNull);

    await stores.plans.keepUnsaved(first);
    await stores.plans.keepUnsaved(second);

    expect(told, 2);
    expect(await countRows('PlanDraft'), 1);
    final later = await restart();
    expect(later.plans.unsaved!.id, second.id);
    expect(later.plans.plans.single.id, first.id);
    await later.plans.dropUnsaved();
    expect(later.plans.unsaved, isNull);
    expect((await restart()).plans.unsaved, isNull);
  });

  test('unsaved changes that cannot be read are left alone', () async {
    await openStores();
    await PlanDraftDao().replace('p', 'not json', DateTime(2026));

    expect((await restart()).plans.unsaved, isNull);
    expect(await countRows('PlanDraft'), 1);
  });
}
