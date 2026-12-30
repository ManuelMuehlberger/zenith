import 'package:zenith/domain/muscle.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/dev/sample_session_store.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/domain/exercise.dart';
import 'package:zenith/domain/plan.dart';
import 'package:zenith/domain/plan_changes.dart';
import 'package:zenith/features/finish/finish_data.dart';

import '../../helpers/gold.dart';
import 'finish_harness.dart';

const _assisted = ExerciseInfo(
  id: 'assisted-pull-up',
  name: 'Assisted pull-up',
  kind: ExerciseKind.strength,
  equipment: Equipment.machine,
);

void main() {
  test('reads the running workout once', () {
    final stores = SampleStores(
      variant: SampleVariant.running,
      now: TestClock().call,
    );

    final data = FinishData.read(stores)!;

    // The day of the workout itself never carries a year.
    expect(data.date, 'Tuesday 22 December');
    expect(data.date, isNot(contains('2026')));
    expect(data.since, 'Change since 16 Dec');
    expect((data.isFirst, data.weeklyGoal), (false, 3));
    expect((data.todayKg, data.startKg), (null, 78.4));
    expect(data.liftedAfter(0), '0');
    expect(data.liftedAfter(1), '500');
    expect(data.liftedAfter(data.workout.setCount), '2,258');
  });

  test('names no day where the changes are from different days', () async {
    final stores = SampleStores(
      variant: SampleVariant.running,
      now: TestClock().call,
    );
    // Last done with the legs, not on 16 December.
    await stores.session.addExercise(
      stores.exercises.all.firstWhere((e) => e.id == 'front-squat'),
    );
    final squat = stores.session.current!.exercises.last;
    await stores.session.logSet(
      squat.id,
      const SetEntry.strength(reps: 8, kg: 60),
    );

    expect(FinishData.read(stores)!.since, 'Change since last time');
  });

  test('takes the time of a workout that was over before now', () {
    final stores = SampleStores(
      variant: SampleVariant.running,
      now: TestClock().call,
    );

    expect(FinishData.read(stores, minutes: 7)!.workout.minutes, 7);
  });

  test('is nothing without a running workout', () {
    expect(FinishData.read(SampleStores()), isNull);
  });

  test('starts the body weight at 70 kg without any entry', () async {
    final stores = SampleStores(variant: SampleVariant.empty);
    await stores.session.startEmpty();

    final data = FinishData.read(stores)!;

    expect((data.isFirst, data.startKg), (true, 70));
    expect(data.since, isNull);
  });

  test('says nothing about weight when none was lifted', () async {
    final stores = SampleStores(variant: SampleVariant.full);
    await stores.session.startEmpty();
    await stores.session.addExercise(
      stores.exercises.all.firstWhere((e) => e.kind == ExerciseKind.cardio),
    );
    final exercise = stores.session.current!.exercises.single;
    await stores.session.logSet(
      exercise.id,
      const SetEntry.cardio(seconds: 600, level: 5),
    );

    expect(FinishData.read(stores)!.liftedAfter(1), isNull);
  });

  test('says nothing about weight where all of it was help', () async {
    final stores = SampleStores(variant: SampleVariant.full);
    await stores.session.startEmpty();
    await stores.session.addExercise(_assisted);
    final exercise = stores.session.current!.exercises.single;
    await stores.session.logSet(
      exercise.id,
      const SetEntry.strength(reps: 10, kg: 20),
    );

    final data = FinishData.read(stores)!;

    expect(data.workout.setCount, 1);
    expect(data.liftedAfter(1), isNull);
  });

  test('names the great jump and its piece of the cover', () {
    final stores = SampleStores(
      variant: SampleVariant.running,
      now: TestClock().call,
    );
    greatJump((stores.session as SampleSessionStore).data, whole: true);

    final jump = FinishData.read(stores)!.jump!;

    expect((jump.exercise, jump.piece), ('Front squat', (exercise: 0, set: 0)));
    expect(jump.percent.round(), 9);
  });

  test('offers what was changed about a plan that is still there', () async {
    final stores = SampleStores(
      variant: SampleVariant.running,
      now: TestClock().call,
    );
    expect(FinishData.read(stores)!.keep, isNull);

    await stores.session.removeExercise(
      stores.session.current!.exercises.last.id,
    );
    final keep = FinishData.read(stores)!.keep!;
    expect((keep.planId, keep.name), ('push-day', 'Push day'));
    expect(keep.changes.single.kind, PlanChangeKind.removed);

    await stores.plans.deletePlan('push-day');
    expect(FinishData.read(stores)!.keep, isNull);
  });

  test('does not offer a deleted exercise for the plan', () async {
    final stores = SampleStores(
      variant: SampleVariant.running,
      now: TestClock().call,
    );
    final own = await stores.exercises.create(
      const OwnExerciseDraft(name: 'Sled', main: Muscle.quads),
    );
    await stores.session.addExercise(own);
    await stores.session.logSet(
      stores.session.current!.exercises.last.id,
      const SetEntry.strength(reps: 8, kg: 40),
    );
    expect(FinishData.read(stores)!.keep!.changes, hasLength(1));

    await stores.exercises.delete(own.id);

    expect(FinishData.read(stores)!.keep, isNull);
  });
}
