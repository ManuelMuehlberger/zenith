import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/dev/sample_session_store.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/domain/exercise.dart';
import 'package:zenith/domain/plan.dart';
import 'package:zenith/domain/session.dart';
import 'package:zenith/features/running/running_controller.dart';

import '../../helpers/gold.dart';

void main() {
  late SampleStores stores;
  late RunningController controller;
  final failures = <String>[];

  void start(SampleVariant variant) {
    failures.clear();
    stores = SampleStores(variant: variant);
    controller = RunningController(stores: stores, onError: failures.add);
    addTearDown(controller.dispose);
  }

  test('logs only the first open set', () async {
    start(SampleVariant.running);
    final exercise = controller.workout!.exercises[1];

    await controller.log(exercise.id, exercise.sets.last.id);
    await controller.log(exercise.id, exercise.sets.first.id);

    expect(controller.exercise(exercise.id)!.sets[1].logged, isNull);
  });

  test('the dumbbells of the gym are kept, one change after another', () async {
    start(SampleVariant.running);
    var drawn = 0;
    controller.drafts.addListener(() => drawn++);
    final gym = controller.dumbbells;

    unawaited(controller.setDumbbells(gym.withOwn(17)));
    await controller.setDumbbells(gym.withOwn(17).withOwn(28.5));

    expect(controller.dumbbells.own, [17, 28.5]);
    expect(stores.profile.profile!.dumbbellsKg.skip(3), [17, 28.5]);
    expect(drawn, 2);
    expect(failures, isEmpty);
  });

  test('keeps drafts until the set is logged', () async {
    start(SampleVariant.running);
    var turned = 0;
    controller.drafts.addListener(() => turned++);
    final exercise = controller.workout!.exercises[1];
    final set = exercise.sets[1];

    controller.change(set, const SetEntry.strength(reps: 5, kg: 30));
    expect(controller.entryOf(set).reps, 5);
    expect(turned, 1);

    await controller.log(exercise.id, set.id);
    expect(controller.setOf(exercise.id, set.id)!.logged!.kg, 30);
  });

  test('gives a cardio set the level of last time, else 5', () {
    start(SampleVariant.running);
    final exercise = controller.workout!.exercises[1];
    final set = exercise.sets[1];

    controller.change(set, const SetEntry.cardio(seconds: 60, level: 0));

    expect(controller.cardioEntryOf(exercise, set).level, 5);
    // What was turned counts, and is not looked up again.
    controller.change(set, const SetEntry.cardio(seconds: 90, level: 8));
    final entry = controller.cardioEntryOf(exercise, set);
    expect((entry.seconds, entry.level), (90, 8));
  });

  test('keeps what was entered when it could not be stored', () async {
    start(SampleVariant.failing);
    final exercise = controller.workout!.exercises[1];
    final open = exercise.sets[1];
    controller.change(open, const SetEntry.strength(reps: 5, kg: 30));

    await controller.log(exercise.id, open.id);
    expect(controller.entryOf(open).kg, 30);

    final logged = exercise.sets.first;
    controller
      ..correct(logged)
      ..change(logged, const SetEntry.strength(reps: 3, kg: 20));
    await controller.save(exercise.id, logged);

    expect(controller.correctingIn(exercise), same(logged));
    expect(controller.entryOf(logged).reps, 3);
  });

  test('says what did not work', () async {
    start(SampleVariant.failing);
    final id = controller.workout!.exercises[1].id;

    await controller.addSet(id);
    expect(await controller.removeSet(id), isNull);
    await controller.extendRest();
    await controller.skipRest();
    expect(await controller.remove(id), isNull);
    expect(await controller.discard(), isFalse);

    expect(failures, [
      "Couldn't add a set",
      "Couldn't remove the set",
      "Couldn't extend the rest",
      "Couldn't skip the rest",
      "Couldn't remove the exercise",
      "Couldn't discard the workout",
    ]);
  });

  test('a move ends correcting and reorders', () async {
    start(SampleVariant.running);
    final exercise = controller.workout!.exercises[1];
    controller.correct(exercise.sets.first);

    await controller.move(exercise.id, 3);

    expect(controller.workout!.exercises[3].id, exercise.id);
    expect(controller.correctingIn(controller.exercise(exercise.id)!), isNull);
  });

  test('closing a correction forgets what was not saved', () {
    start(SampleVariant.running);
    final exercise = controller.workout!.exercises[1];
    final logged = exercise.sets.first;
    controller
      ..correct(logged)
      ..change(logged, const SetEntry.strength(reps: 3, kg: 20))
      ..closeCorrection();

    expect(controller.correctingIn(exercise), isNull);
    expect(stores.session.draftOf(logged), isNull);
  });

  test('says when a move did not work', () async {
    start(SampleVariant.failing);

    await controller.move(controller.workout!.exercises[1].id, 3);

    expect(failures, ["Couldn't move the exercise"]);
  });

  test('keeps tapped plates until there is no load to keep', () {
    start(SampleVariant.running);
    final id = controller.workout!.exercises[1].id;

    controller.keepPlates(id, [10, 5]);
    expect(controller.session.platesOf(id), [10, 5]);
    controller.keepPlates(id, null);

    expect(controller.session.platesOf(id), isNull);
  });

  testWidgets('the buttons are locked for a moment after a set', (
    tester,
  ) async {
    start(SampleVariant.running);
    final exercise = controller.workout!.exercises[1];
    var presses = 0;
    controller.press(() => presses++);

    await controller.log(exercise.id, exercise.sets[1].id);
    controller.press(() => presses++);
    await tester.pump(const Duration(milliseconds: 499));
    controller.press(() => presses++);
    expect(presses, 1);
    await tester.pump(const Duration(milliseconds: 1));
    controller.press(() => presses++);

    expect(presses, 2);
    stores.session.skipRest();
  });

  test('reads the best of an exercise once', () {
    start(SampleVariant.running);
    final id = stores.session.current!.exercises.first.exercise.id;

    expect(controller.bestOf(id), same(controller.bestOf(id)));
    controller.noteLogged('a');
    expect(controller.lastLogged!.setId, 'a');
  });

  testWidgets('finds the great jump after a set, not on a turn', (
    tester,
  ) async {
    start(SampleVariant.running);
    greatJump((stores.session as SampleSessionStore).data, logged: 0);
    var told = 0;
    controller.addListener(() => told++);
    await tester.pump();
    expect(controller.jump, isNull);

    final squat = controller.workout!.exercises.first;
    await stores.session.logSet(
      squat.id,
      const SetEntry.strength(reps: 5, kg: 100),
    );
    expect(controller.jump, isNull, reason: 'not before the frame');
    await tester.pump();

    expect(controller.jump!.setId, squat.sets.first.id);
    final before = told;
    controller.change(
      controller.workout!.exercises.first.sets[1],
      const SetEntry.strength(reps: 5, kg: 105),
    );
    await tester.pump();
    expect(told, before);
  });

  test('a set without a planned weight starts with a weight', () async {
    start(SampleVariant.running);
    await controller.stores.session.addExercise(
      controller.stores.exercises.all.firstWhere(
        (e) =>
            e.equipment == Equipment.barbell &&
            controller.workout!.exercises.every((o) => o.exercise.id != e.id),
      ),
    );
    final set = controller.workout!.exercises.last.sets.first;

    expect(controller.entryOf(set).kg, greaterThanOrEqualTo(20));
    expect(
      controller.entryOf(const SessionSet(id: 'gone', planned: SetEntry())).kg,
      0,
    );
  });

  test('a new kind leaves the values the open set shows', () async {
    start(SampleVariant.running);
    final exercise = controller.workout!.exercises[1];
    final set = exercise.sets[1];
    final shown = controller.entryOf(set);

    await controller.setKind(exercise.id, set.id, SetKind.warmUp);

    final changed = controller.setOf(exercise.id, set.id)!;
    expect(changed.kind, SetKind.warmUp);
    final now = controller.entryOf(changed);
    expect((now.kg, now.reps), (shown.kg, shown.reps));
  });

  test('removes any set by its id, and Undo brings it back', () async {
    start(SampleVariant.running);
    final exercise = controller.workout!.exercises[1];
    final first = exercise.sets.first.id;

    final undo = await controller.removeSet(exercise.id, setId: first);

    expect(controller.setOf(exercise.id, first), isNull);
    await controller.undo(undo!);
    expect(controller.setOf(exercise.id, first), isNotNull);
    expect(failures, isEmpty);
  });

  test('changes a coming set and tells what shows its numbers', () async {
    start(SampleVariant.running);
    var drawn = 0;
    controller.drafts.addListener(() => drawn++);
    final exercise = controller.workout!.exercises[1];
    final set = exercise.sets.last;

    await controller.changeAhead(
      exercise.id,
      set,
      const SetEntry.strength(reps: 3, kg: 42.5),
    );

    final changed = controller.setOf(exercise.id, set.id)!;
    expect(controller.entryOf(changed).kg, 42.5);
    expect((changed.planned.reps, changed.hasOwnWeight), (3, true));
    expect(drawn, 1);
  });

  test('shows what a coming set was turned to before it is stored', () async {
    start(SampleVariant.running);
    final exercise = controller.workout!.exercises[1];
    final set = exercise.sets.last;
    expect(controller.isAhead(exercise.id, set), isTrue);
    expect(controller.isAhead(exercise.id, exercise.sets[1]), isFalse);
    expect(controller.isAhead(exercise.id, exercise.sets.first), isFalse);

    controller.enter(
      exercise.id,
      set,
      const SetEntry.strength(reps: 9, kg: 45),
    );
    expect(controller.entryOf(set).kg, 45);
    await Future<void>.delayed(Duration.zero);

    final changed = controller.setOf(exercise.id, set.id)!;
    expect((changed.planned.kg, changed.planned.reps), (45, 9));
    expect(stores.session.draftOf(changed), isNull);

    final up = exercise.sets[1];
    controller.enter(exercise.id, up, const SetEntry.strength(reps: 2, kg: 45));
    expect(stores.session.draftOf(up)!.reps, 2);
  });

  testWidgets('the great jump goes with its removed set', (tester) async {
    start(SampleVariant.running);
    greatJump((stores.session as SampleSessionStore).data, logged: 0);
    final squat = controller.workout!.exercises.first;
    await stores.session.logSet(
      squat.id,
      const SetEntry.strength(reps: 5, kg: 100),
    );
    await tester.pump();
    expect(controller.jump!.setId, squat.sets.first.id);

    await controller.removeSet(squat.id, setId: squat.sets.first.id);
    await tester.pump();

    expect(controller.jump, isNull);
  });

  test('passes the choice after a break on to the store', () async {
    start(SampleVariant.running);
    expect(controller.lighter, isNull);
    await controller.chooseLighter(20);
    expect(failures, isEmpty);
  });

  test('the highest level is the one of the gym', () async {
    start(SampleVariant.running);
    expect(controller.highestLevel, 20);
    await stores.profile.save(
      stores.profile.profile!.copyWith(highestLevel: 32),
    );
    expect(controller.highestLevel, 32);
  });
}
