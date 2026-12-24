import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/domain/cover.dart';
import 'package:zenith/domain/exercise.dart';
import 'package:zenith/domain/plan.dart';
import 'package:zenith/features/plan/plan_controller.dart';

import 'plan_harness.dart';

List<String> _names(WorkoutPlan plan) => [
  for (final e in plan.exercises) e.exercise.name,
];

void main() {
  test('nothing is stored before saving', () async {
    final stores = sampleStores();
    final controller = controllerOf(stores);
    expect(controller.changed, isFalse);

    controller.setStyle(CoverStyle.rings);
    controller.nameField.text = 'Heavy push';
    await controller.flush();

    expect(controller.changed, isTrue);
    expect(pushDayOf(stores).name, 'Push day');
    expect(stores.plans.unsaved!.name, 'Heavy push');
    expect(stores.plans.unsaved!.style, CoverStyle.rings);

    expect(await controller.save(), isTrue);

    expect(pushDayOf(stores).name, 'Heavy push');
    expect(pushDayOf(stores).style, CoverStyle.rings);
    expect(stores.plans.unsaved, isNull);
    expect(controller.changed, isFalse);
  });

  test('changes that are taken back leave nothing unsaved', () async {
    final stores = sampleStores();
    final controller = controllerOf(stores);

    controller.nameField.text = 'Heavy push';
    controller.move(0, 1);
    await controller.flush();
    expect(stores.plans.unsaved, isNotNull);

    controller.nameField.text = 'Push day ';
    controller.move(1, 0);
    await controller.flush();

    expect(controller.changed, isFalse);
    expect(stores.plans.unsaved, isNull);
  });

  test('discarding leaves the stored workout', () async {
    final stores = sampleStores();
    final controller = controllerOf(stores);
    final removed = controller.remove(controller.plan.exercises.first.id)!;

    await controller.discard();
    await controller.restore(removed);
    controller.setStyle(CoverStyle.rings);
    await controller.flush();

    expect(stores.plans.unsaved, isNull);
    expect(pushDayOf(stores).exercises, hasLength(4));
  });

  test('a new workout has nothing to save while it is empty', () async {
    final stores = sampleStores(SampleVariant.empty);
    final controller = controllerOf(stores, planId: null);

    controller.setStyle(CoverStyle.bloom);
    controller.setColor(CoverColor.night);
    await controller.flush();

    expect(controller.changed, isFalse);
    expect(await controller.save(), isTrue);
    expect(stores.plans.plans, isEmpty);
    expect(stores.plans.unsaved, isNull);
    expect(controller.stored, isFalse);
  });

  test('a new workout is saved in the folder it started in', () async {
    final stores = sampleStores();
    final folder = stores.plans.folders.first.id;
    final first = PlanController(
      store: stores.plans,
      exercises: stores.exercises,
      folderId: folder,
    );
    first.nameField.text = 'Hotel';
    await first.flush();
    first.dispose();

    // The draft keeps the folder over the end of the app.
    final id = stores.plans.unsaved!.id;
    final again = controllerOf(stores, planId: id);
    expect(again.stored, isFalse);
    expect(again.nameField.text, 'Hotel');
    await again.save();

    final saved = stores.plans.plans.firstWhere((plan) => plan.id == id);
    expect((saved.name, saved.folderId), ('Hotel', folder));
  });

  test('a folder that is gone is not saved', () async {
    final stores = sampleStores(SampleVariant.empty);
    final controller = controllerOf(stores, planId: null);
    final other = PlanController(
      store: stores.plans,
      exercises: stores.exercises,
      folderId: 'gone',
    );
    addTearDown(other.dispose);

    other.addExercises(['bench-press']);
    await other.save();

    expect(controller.changed, isFalse);
    final saved = stores.plans.plans.single;
    expect((saved.name, saved.folderId), ('Workout', null));
    expect(saved.exercises.single.sets, hasLength(3));
  });

  test('unsaved changes are on the page again', () async {
    final stores = sampleStores();
    final first = PlanController(
      store: stores.plans,
      exercises: stores.exercises,
      planId: 'push-day',
    );
    first.nameField.text = 'Heavy push';
    await first.flush();
    first.dispose();
    await pumpEventQueue();

    final again = controllerOf(stores);

    expect(again.nameField.text, 'Heavy push');
    expect(again.changed, isTrue);
    expect(again.stored, isTrue);
  });

  test('unsaved changes that say nothing new are dropped', () async {
    final stores = sampleStores();
    await stores.plans.keepUnsaved(pushDayOf(stores));

    final controller = controllerOf(stores);
    await controller.flush();

    expect(controller.changed, isFalse);
    expect(stores.plans.unsaved, isNull);
  });

  test('a failed save keeps the changes on the page', () async {
    final stores = sampleStores(SampleVariant.failing);
    var failures = 0;
    final controller = controllerOf(stores, onWriteFailed: () => failures++);

    controller.setStyle(CoverStyle.rings);
    await controller.flush();
    expect(failures, 0);

    expect(await controller.save(), isFalse);
    await controller.setFolder(null);

    expect(failures, 2);
    expect(controller.changed, isTrue);
    expect(controller.plan.style, CoverStyle.rings);
    expect(pushDayOf(stores).style, CoverStyle.mosaic);
  });

  test('a folder is changed at once, the rest stays unsaved', () async {
    final stores = sampleStores();
    final controller = controllerOf(stores);
    controller.setStyle(CoverStyle.rings);
    final folder = stores.plans.folders.first.id;

    await controller.setFolder(folder);

    expect(pushDayOf(stores).folderId, folder);
    expect(pushDayOf(stores).style, CoverStyle.mosaic);
    expect(controller.plan.style, CoverStyle.rings);
    expect(controller.changed, isTrue);
  });

  test('moves and takes back a removal', () async {
    final stores = sampleStores();
    final controller = controllerOf(stores);

    controller.move(0, 1);
    controller.move(5, 0);
    expect(_names(controller.plan).first, 'Overhead press');

    final removed = controller.remove(controller.plan.exercises.first.id)!;
    await controller.save();
    expect(pushDayOf(stores).exercises, hasLength(3));

    await controller.restore(removed);
    await controller.save();
    expect(_names(pushDayOf(stores)).first, 'Overhead press');
  });

  test('a removal is taken back after the page is closed', () async {
    final stores = sampleStores();
    final controller = PlanController(
      store: stores.plans,
      exercises: stores.exercises,
      planId: 'push-day',
    );
    final removed = controller.remove(controller.plan.exercises.last.id)!;
    await controller.save();
    controller.dispose();
    await pumpEventQueue();

    final other = controllerOf(stores);
    other.setStyle(CoverStyle.rings);
    await other.save();
    await controller.restore(removed);

    expect(pushDayOf(stores).exercises, hasLength(4));
    expect(pushDayOf(stores).style, CoverStyle.rings);
  });

  test('a removal taken back after leaving stores no new workout', () async {
    final stores = sampleStores();
    final count = stores.plans.plans.length;
    final controller = PlanController(
      store: stores.plans,
      exercises: stores.exercises,
    );
    controller.addExercises(['bench-press']);
    final removed = controller.remove(controller.plan.exercises.single.id)!;
    await controller.flush();
    expect(controller.changed, isFalse);
    controller.dispose();

    await controller.restore(removed);

    expect(stores.plans.plans, hasLength(count));
    expect(stores.plans.unsaved, isNull);
  });

  test('a swap keeps sets and rest, bodyweight starts without weight', () {
    final stores = sampleStores();
    final controller = controllerOf(stores);
    final bodyweight = stores.exercises.all.firstWhere(
      (e) =>
          e.kind == ExerciseKind.strength &&
          e.equipment == Equipment.bodyweight,
    );
    final first = controller.plan.exercises.first;

    final old = controller.swap(first.id, 'front-squat')!;
    var now = controller.plan.exercises.first;
    expect(now.exercise.name, 'Front squat');
    expect(now.sets.map((s) => s.kg), everyElement(62.5));
    expect(now.restSeconds, first.restSeconds);

    controller.swap(now.id, bodyweight.id);
    now = controller.plan.exercises.first;
    expect(now.sets, hasLength(4));
    expect(now.sets.map((s) => s.kg), everyElement(0));

    controller.restore(old, replacing: true);
    expect(_names(controller.plan).first, 'Bench press');
    expect(controller.plan.exercises, hasLength(4));
  });

  test('a swap to cardio takes its usual sets', () {
    final stores = sampleStores();
    final controller = controllerOf(stores);
    final cardio = stores.exercises.all.firstWhere(
      (e) => e.kind == ExerciseKind.cardio,
    );

    controller.swap(controller.plan.exercises.first.id, cardio.id);

    expect(controller.plan.exercises.first.sets.single.seconds, 600);
    expect(controller.swap('nothing', cardio.id), isNull);
  });

  test('duplicates, shows the copy and takes it back', () async {
    final stores = sampleStores();
    final controller = controllerOf(stores);
    final count = stores.plans.plans.length;

    final undo = (await controller.duplicate())!;
    expect(controller.plan.name, 'Push day copy');
    expect(controller.nameField.text, 'Push day copy');
    expect(stores.plans.plans, hasLength(count + 1));

    await undo();
    expect(controller.plan.id, 'push-day');
    expect(stores.plans.plans, hasLength(count));
  });

  test('a new workout with only a picture can be saved', () async {
    final folder = Directory.systemTemp.createTempSync('zenith_cover');
    addTearDown(() => folder.deleteSync(recursive: true));
    final stores = sampleStores();
    final controller = PlanController(
      store: stores.plans,
      exercises: stores.exercises,
      pickImage: () async => '${folder.path}/cover_a.jpg',
    );
    addTearDown(controller.dispose);

    expect(controller.changed, isFalse);
    expect(await controller.choosePicture(), isTrue);
    expect(controller.changed, isTrue);
  });

  test('a copy keeps the own picture, saved or not', () async {
    final folder = Directory.systemTemp.createTempSync('zenith_cover');
    addTearDown(() => folder.deleteSync(recursive: true));
    final stores = sampleStores();
    final controller = PlanController(
      store: stores.plans,
      exercises: stores.exercises,
      planId: 'push-day',
      pickImage: () async => '${folder.path}/cover_a.jpg',
    );
    addTearDown(controller.dispose);

    expect(await controller.choosePicture(), isTrue);
    expect(controller.changed, isTrue);
    await controller.duplicate();

    expect(controller.plan.name, 'Push day copy');
    expect(controller.plan.coverImage, 'cover_a.jpg');
    expect(pushDayOf(stores).coverImage, isNull);
  });

  test('duplicates what is on the page', () async {
    final stores = sampleStores();
    final controller = controllerOf(stores);
    controller.move(0, 1);
    await controller.flush();

    final undo = (await controller.duplicate())!;

    final copy = stores.plans.plans.firstWhere(
      (p) => p.id != 'push-day' && p.name == 'Push day copy',
    );
    expect(_names(copy).first, 'Overhead press');
    expect(copy.exercises.first.id, isNot(pushDayOf(stores).exercises[1].id));
    expect(_names(pushDayOf(stores)).first, 'Bench press');
    expect(controller.changed, isFalse);
    expect(stores.plans.unsaved, isNull);

    await undo();

    expect(controller.plan.id, 'push-day');
    expect(_names(controller.plan).first, 'Overhead press');
    expect(controller.changed, isTrue);
    expect(_names(stores.plans.unsaved!).first, 'Overhead press');
  });

  test('deleting takes the unsaved changes along, undo brings them', () async {
    final stores = sampleStores();
    final controller = controllerOf(stores);
    controller.setStyle(CoverStyle.rings);
    await controller.flush();

    final undo = (await controller.delete())!;
    expect(stores.plans.unsaved, isNull);

    await undo();
    expect(pushDayOf(stores).style, CoverStyle.mosaic);
    expect(stores.plans.unsaved!.style, CoverStyle.rings);
  });

  test('deletes and takes it back', () async {
    final stores = sampleStores();
    final controller = controllerOf(stores);

    final undo = (await controller.delete())!;
    expect(stores.plans.plans.any((p) => p.id == 'push-day'), isFalse);

    await undo();
    expect(pushDayOf(stores).name, 'Push day');
  });

  test('a workout that was never stored has nothing to delete', () async {
    final controller = controllerOf(sampleStores(), planId: null);

    expect(await controller.duplicate(), isNull);
    expect(await controller.delete(), isNull);
  });

  test('creates a folder and follows its removal', () async {
    final stores = sampleStores();
    final controller = controllerOf(stores);

    expect(await controller.createFolder(' Gym '), isTrue);
    expect(controller.folderName, 'Gym');

    await stores.plans.removeFolder(controller.plan.folderId!);
    expect(controller.folderName, isNull);
    expect(controller.plan.folderId, isNull);
  });

  test('names the styles', () {
    expect(CoverStyle.values.map(styleName), [
      'Mosaic',
      'Rings',
      'Horizon',
      'Bloom',
    ]);
  });
}
