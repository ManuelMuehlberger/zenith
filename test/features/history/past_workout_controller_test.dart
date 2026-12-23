import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/domain/plan.dart';

import 'history_harness.dart';

const _heavier = SetEntry.strength(reps: 5, kg: 70);

void main() {
  test('shows a correction at once and writes it', () async {
    final stores = sampleStores();
    final id = december(stores, 16).id;
    final controller = controllerOf(stores, id);
    addTearDown(controller.dispose);
    final bench = controller.workout!.exercises.first;
    var changes = 0;
    controller.addListener(() => changes++);

    controller.setSets(bench.id, [_heavier]);

    expect(controller.workout!.exercises.first.sets, [_heavier]);
    expect(changes, greaterThan(0));
    expect(await controller.flush(), isTrue);
    expect(stored(stores, id).exercises.first.sets.single.kg, 70);
    expect(controller.summary, isNotNull);
  });

  test('keeps the last of quick corrections', () async {
    final stores = sampleStores();
    final id = december(stores, 16).id;
    final controller = controllerOf(stores, id);
    addTearDown(controller.dispose);

    controller
      ..setFeeling(mood: 1, note: 'a')
      ..setFeeling(mood: 2, note: 'ab');
    await controller.flush();

    expect(stored(stores, id).mood, 2);
    expect(stored(stores, id).note, 'ab');
  });

  test('takes a mood back', () async {
    final stores = sampleStores();
    final id = december(stores, 16).id;
    final controller = controllerOf(stores, id);
    addTearDown(controller.dispose);

    controller.setFeeling(mood: null, note: '');
    expect(controller.workout!.mood, isNull);
    await controller.flush();

    expect(stored(stores, id).mood, isNull);
  });

  test('says when a write fails and keeps the value', () async {
    final stores = sampleStores(SampleVariant.failing);
    final id = stores.history.workouts.first.id;
    var failures = 0;
    final controller = controllerOf(stores, id)
      ..onWriteFailed = () => failures++;
    addTearDown(controller.dispose);

    controller.setFeeling(mood: 1, note: '');

    expect(await controller.flush(), isFalse);
    expect(failures, greaterThan(0));
    expect(controller.workout!.mood, 1);
  });

  test('keeps the workout on screen after deleting, undo restores', () async {
    final stores = sampleStores();
    final id = december(stores, 16).id;
    final controller = controllerOf(stores, id);
    addTearDown(controller.dispose);
    controller.setFeeling(mood: 1, note: '');

    final undo = await controller.delete();

    expect(controller.workout!.name, 'Push day');
    await undo();
    expect(stored(stores, id).mood, 1);
  });

  test('has nothing for an unknown id', () {
    final controller = controllerOf(sampleStores(), 'nothing');
    addTearDown(controller.dispose);

    expect(controller.workout, isNull);
    expect(controller.summary, isNull);
  });
}
