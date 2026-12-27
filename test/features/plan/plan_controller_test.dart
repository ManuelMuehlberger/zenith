import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/domain/cover.dart';
import 'package:zenith/domain/exercise.dart';
import 'package:zenith/domain/later_writer.dart';
import 'package:zenith/domain/plan.dart';
import 'package:zenith/features/plan/plan_controller.dart';

import 'plan_harness.dart';

List<String> _names(WorkoutPlan plan) => [
  for (final e in plan.exercises) e.exercise.name,
];

void main() {
  test('a change is stored at once, typing after a pause', () async {
    final stores = sampleStores();
    final controller = controllerOf(stores);

    controller.setStyle(CoverStyle.rings);
    await pumpEventQueue();
    expect(pushDayOf(stores).style, CoverStyle.rings);

    controller.nameField.text = 'Heavy push';
    await pumpEventQueue();
    expect(pushDayOf(stores).name, 'Push day');

    await Future<void>.delayed(LaterWriter.pause * 1.5);
    expect(pushDayOf(stores).name, 'Heavy push');
  });

  test('a name left empty is stored as Workout', () async {
    final stores = sampleStores();
    final controller = controllerOf(stores);

    controller.nameField.text = '';
    await controller.flush();

    expect(pushDayOf(stores).name, 'Workout');
    expect(controller.nameField.text, '');
  });

  test('leaving says what changed and takes all of it back', () async {
    final stores = sampleStores();
    final controller = controllerOf(stores);
    final folder = stores.plans.folders.first.id;
    final before = pushDayOf(stores);
    controller.setStyle(CoverStyle.rings);
    controller.move(0, 1);
    await controller.setFolder(folder);

    final left = controller.leave()!;
    expect(left.text, 'Push day changed');
    await left.undo();

    final now = pushDayOf(stores);
    expect(now.style, CoverStyle.mosaic);
    expect(now.folderId, before.folderId);
    expect(_names(now), _names(before));
  });

  test('leaving says nothing when all is as before', () async {
    final stores = sampleStores();
    final controller = controllerOf(stores);
    expect(controller.leave(), isNull);

    controller.move(0, 1);
    controller.move(1, 0);
    controller.nameField.text = 'Push day ';

    expect(controller.leave(), isNull);
    await pumpEventQueue();
    expect(pushDayOf(stores).name, 'Push day');
  });

  test('a new workout is stored with its first cover', () async {
    final stores = sampleStores(SampleVariant.empty);
    final controller = controllerOf(stores, planId: null);
    expect(controller.stored, isFalse);

    controller.setStyle(CoverStyle.bloom);
    await controller.flush();

    expect(stores.plans.plans.single.name, 'Workout');
    final left = controller.leave()!;
    expect(left.text, 'Workout added');
    await left.undo();
    expect(stores.plans.plans, isEmpty);
  });

  test('a new workout that is emptied again does not stay', () async {
    final stores = sampleStores(SampleVariant.empty);
    final controller = controllerOf(stores, planId: null);
    controller.nameField.text = 'Hotel';
    await controller.flush();
    expect(stores.plans.plans, hasLength(1));

    controller.nameField.text = '  ';
    await controller.flush();

    expect(stores.plans.plans, isEmpty);
    expect(controller.leave(), isNull);
  });

  test('a new workout is stored in the folder it started in', () async {
    final stores = sampleStores();
    final folder = stores.plans.folders.first.id;
    final controller = PlanController(
      store: stores.plans,
      exercises: stores.exercises,
      folderId: folder,
    );
    addTearDown(controller.dispose);

    controller.addExercises(['bench-press']);
    await controller.flush();

    final saved = stores.plans.plans.firstWhere(
      (plan) => plan.id == controller.plan.id,
    );
    expect((saved.name, saved.folderId), ('Workout', folder));
    // As bench press is usually done.
    expect(saved.exercises.single.sets, hasLength(4));
  });

  test('cardio swapped for strength starts with 3 sets of 10', () {
    final controller = controllerOf(sampleStores());
    controller.addExercises(['treadmill']);
    final ride = controller.plan.exercises.last;

    controller.swap(ride.id, 'front-squat');

    expect(
      [for (final set in controller.plan.exercises.last.sets) set.reps],
      [10, 10, 10],
    );
  });

  test('knows whether the workout was made on the page', () async {
    final stores = sampleStores();
    final controller = controllerOf(stores, planId: null);
    expect((controller.isNew, controller.stored), (true, false));

    controller.addExercises(['bench-press']);
    expect((controller.isNew, controller.stored), (true, true));

    await controller.duplicate();
    expect(controller.isNew, isFalse);
    expect(controllerOf(stores).isNew, isFalse);
  });

  test('a folder that is gone is not stored', () async {
    final stores = sampleStores(SampleVariant.empty);
    final controller = PlanController(
      store: stores.plans,
      exercises: stores.exercises,
      folderId: 'gone',
    );
    addTearDown(controller.dispose);

    controller.addExercises(['bench-press']);
    await controller.flush();

    expect(stores.plans.plans.single.folderId, isNull);
  });

  test('a failed write keeps the changes and tries again', () async {
    final stores = sampleStores(SampleVariant.failing);
    var failures = 0;
    final controller = controllerOf(stores, onWriteFailed: () => failures++);

    controller.setStyle(CoverStyle.rings);
    expect(await controller.flush(), isFalse);

    expect(failures, 2);
    expect(controller.plan.style, CoverStyle.rings);
    expect(pushDayOf(stores).style, CoverStyle.mosaic);
  });

  test('moves and takes back a removal', () async {
    final stores = sampleStores();
    final controller = controllerOf(stores);

    controller.move(0, 1);
    controller.move(5, 0);
    expect(_names(controller.plan).first, 'Overhead press');

    final removed = controller.remove(controller.plan.exercises.first.id)!;
    await controller.flush();
    expect(pushDayOf(stores).exercises, hasLength(3));

    await controller.restore(removed);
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
    await controller.flush();
    controller.dispose();
    await pumpEventQueue();

    final other = controllerOf(stores);
    other.setStyle(CoverStyle.rings);
    await other.flush();
    await controller.restore(removed);

    expect(pushDayOf(stores).exercises, hasLength(4));
    expect(pushDayOf(stores).style, CoverStyle.rings);
  });

  test('another page follows what is stored meanwhile', () async {
    final stores = sampleStores();
    final first = controllerOf(stores);
    final second = controllerOf(stores);

    first.nameField.text = 'Heavy push';
    await first.flush();

    expect(second.nameField.text, 'Heavy push');
    expect(second.plan.name, 'Heavy push');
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
    expect(controller.leave(), isNull);
    controller.dispose();

    await controller.restore(removed);

    expect(stores.plans.plans, hasLength(count));
  });

  test('a swap keeps sets and rest, with the weight of the new one', () {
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
    expect(now.sets.map((s) => s.kg), everyElement(70));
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
    controller.move(0, 1);

    final undo = (await controller.duplicate())!;
    expect(controller.plan.name, 'Push day copy');
    expect(controller.nameField.text, 'Push day copy');
    expect(stores.plans.plans, hasLength(count + 1));
    expect(_names(pushDayOf(stores)).first, 'Overhead press');
    expect(controller.leave(), isNull);

    await undo();
    expect(controller.plan.id, 'push-day');
    expect(stores.plans.plans, hasLength(count));
    expect(controller.leave()!.text, 'Push day changed');
  });

  test('a new workout with only a picture is stored', () async {
    final folder = Directory.systemTemp.createTempSync('zenith_cover');
    addTearDown(() => folder.deleteSync(recursive: true));
    final stores = sampleStores();
    final controller = PlanController(
      store: stores.plans,
      exercises: stores.exercises,
      pickImage: () async => '${folder.path}/cover_a.jpg',
    );
    addTearDown(controller.dispose);

    expect(controller.stored, isFalse);
    expect(await controller.choosePicture(), isTrue);
    expect(controller.stored, isTrue);
  });

  test('deletes with what was just changed and takes it back', () async {
    final stores = sampleStores();
    final controller = controllerOf(stores);
    controller.move(0, 1);

    final undo = (await controller.delete())!;
    expect(stores.plans.plans.any((p) => p.id == 'push-day'), isFalse);
    expect(controller.leave(), isNull);

    await undo();
    expect(_names(pushDayOf(stores)).first, 'Overhead press');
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
      'Thread',
      'Braid',
    ]);
  });
}
