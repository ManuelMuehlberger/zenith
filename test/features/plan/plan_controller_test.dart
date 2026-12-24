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
  test('a new workout is not stored while it is empty', () async {
    final stores = sampleStores(SampleVariant.empty);
    final controller = controllerOf(stores, planId: null);

    controller.setStyle(CoverStyle.bloom);
    controller.setColor(CoverColor.night);
    await controller.flush();

    expect(stores.plans.plans, isEmpty);
    expect(controller.stored, isFalse);
  });

  test('a new workout can start in a folder', () async {
    final stores = sampleStores(SampleVariant.empty);
    final controller = PlanController(
      store: stores.plans,
      exercises: stores.exercises,
      folderId: 'travel',
    );

    controller.nameField.text = 'Hotel';
    await controller.flush();

    expect(stores.plans.plans.single.folderId, 'travel');
    controller.dispose();
  });

  test('a name alone stores it, emptied again it is dropped', () async {
    final stores = sampleStores(SampleVariant.empty);
    final controller = PlanController(
      store: stores.plans,
      exercises: stores.exercises,
    );

    controller.nameField.text = ' Legs ';
    await controller.flush();
    expect(stores.plans.plans.single.name, 'Legs');

    controller.nameField.text = '';
    await controller.flush();
    expect(stores.plans.plans.single.name, 'Workout');
    controller.dispose();
    await pumpEventQueue();

    expect(stores.plans.plans, isEmpty);
  });

  test('exercises alone store it as Workout', () async {
    final stores = sampleStores(SampleVariant.empty);
    final controller = controllerOf(stores, planId: null);

    controller.addExercises(['bench-press']);
    await controller.flush();

    final saved = stores.plans.plans.single;
    expect(saved.name, 'Workout');
    expect(saved.exercises.single.sets, hasLength(3));
    expect((saved.style, saved.color), (CoverStyle.mosaic, CoverColor.orange));
  });

  test('a failed write keeps the change and the next one carries it', () async {
    final stores = sampleStores(SampleVariant.failing);
    var failures = 0;
    final controller = controllerOf(stores, onWriteFailed: () => failures++);

    controller.setStyle(CoverStyle.rings);
    expect(await controller.flush(), isFalse);

    expect(failures, greaterThan(0));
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
    controller.dispose();
    await pumpEventQueue();

    final other = controllerOf(stores);
    other.setStyle(CoverStyle.rings);
    await other.flush();
    await controller.restore(removed);

    expect(pushDayOf(stores).exercises, hasLength(4));
    expect(pushDayOf(stores).style, CoverStyle.rings);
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
    await controller.flush();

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
