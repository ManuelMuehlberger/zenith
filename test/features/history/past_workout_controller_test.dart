import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/domain/plan.dart';
import 'package:zenith/domain/session.dart';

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

  test('a corrected workout keeps its own picture', () async {
    final stores = sampleStores();
    final plan = stores.plans.plans.first;
    await stores.session.start(
      WorkoutPlan(
        id: plan.id,
        name: plan.name,
        style: plan.style,
        color: plan.color,
        coverImage: 'cover_a.jpg',
        exercises: plan.exercises,
      ),
    );
    final running = stores.session.current!.exercises.first;
    await stores.session.logSet(running.id, running.sets.first.planned);
    final done = await stores.session.finish(const FinishDetails(minutes: 5));
    final controller = controllerOf(stores, done.id);
    addTearDown(controller.dispose);

    controller.setSets(controller.workout!.exercises.first.id, [_heavier]);

    expect(controller.workout!.coverImage, 'cover_a.jpg');
    expect(await controller.flush(), isTrue);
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

  test('takes a correction after the page is closed', () async {
    final stores = sampleStores();
    final id = stores.history.workouts.first.id;
    final controller = controllerOf(stores, id);
    final done = controller.workout!.exercises.first;
    controller.dispose();

    controller.setSets(done.id, const [SetEntry(reps: 3, kg: 10)]);
    await pumpEventQueue();

    final now = stores.history.workouts.firstWhere((w) => w.id == id);
    expect(now.exercises.first.sets.single.reps, 3);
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

  test('shows the time once it is stored, after what came before', () async {
    final stores = sampleStores();
    final id = december(stores, 16).id;
    final controller = controllerOf(stores, id);
    addTearDown(controller.dispose);
    controller.setFeeling(mood: 1, note: '');

    final saved = controller.saveMinutes(61);
    expect(controller.workout!.minutes, 52);

    expect(await saved, isTrue);
    expect(controller.workout!.minutes, 61);
    expect(stored(stores, id).mood, 1);
  });

  test('a time that cannot be written is not shown', () async {
    final stores = sampleStores(SampleVariant.failing);
    final id = stores.history.workouts.first.id;
    var failures = 0;
    final controller = controllerOf(stores, id)
      ..onWriteFailed = () => failures++;
    addTearDown(controller.dispose);
    final before = controller.workout!.minutes;

    expect(await controller.saveMinutes(before + 1), isFalse);

    expect(failures, 1);
    expect(controller.workout!.minutes, before);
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
