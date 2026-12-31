import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/domain/auto_backup.dart';
import 'package:zenith/domain/exercise.dart';
import 'package:zenith/domain/insights.dart';
import 'package:zenith/domain/muscle.dart';
import 'package:zenith/domain/plan.dart';
import 'package:zenith/domain/profile.dart';
import 'package:zenith/domain/session.dart';
import 'package:zenith/domain/stores.dart';

/// Reads everything a screen can read.
void readAll(AppStores stores) {
  final exercise = stores.exercises.all.first;
  for (final frame in Timeframe.values) {
    for (final unit in VolumeUnit.values) {
      final volume = stores.insights.volume(frame, unit: unit);
      expect(volume.byMuscle, hasLength(Muscle.values.length));
      expect(
        volume.blocks,
        hasLength(switch (frame) {
          Timeframe.months6 => 26,
          // A block for each month since the first workout.
          Timeframe.all => volume.blocks.length,
          _ => 18,
        }),
      );
    }
    stores.insights.volume(frame, muscle: Muscle.back, block: 3);
    stores.insights.strength(frame);
    stores.insights.strength(frame, muscle: Muscle.chest);
    stores.insights.exercise(exercise.id, frame);
    stores.insights.bodyWeight(frame);
  }
  stores.insights.workoutTime();
  stores.insights.suggestions();
  stores.insights.achievements();
  for (final workout in stores.history.workouts) {
    stores.insights.summary(workout);
  }
  stores.plans.draftPlan();
  stores.plans.plannedFor(exercise);
}

void main() {
  test('every variant builds and can be read', () {
    for (final variant in SampleVariant.values) {
      final stores = SampleStores(variant: variant);

      expect(stores.variant, variant);
      expect(stores.profile.profile?.name, 'Alex');
      expect(stores.exercises.all, hasLength(22));
      readAll(stores);
    }
  });

  test('today is 22 December 2026 and the clock runs', () async {
    final stores = SampleStores();
    final start = stores.now();
    await Future<void>.delayed(const Duration(milliseconds: 20));

    expect([start.year, start.month, start.day], [2026, 12, 22]);
    expect(stores.now().isAfter(start), isTrue);
  });

  test('a saved backup is noted on the sample phone', () async {
    final now = DateTime(2026, 12, 22, 18);
    final stores = SampleStores(now: () => now);
    expect(stores.phone!.lastBackup, isNull);

    await stores.backup.save();

    expect(stores.phone!.lastBackup, now);
  });

  test('the automatic backup is off and opens the sample backup', () async {
    final stores = SampleStores();
    final backup = stores.sampleAutoBackup;
    expect(stores.autoBackup, same(backup));
    expect(backup.state, AutoBackupState.off);
    final opened = await backup.openDay((
      id: 'a',
      savedAt: DateTime(2026),
      phone: null,
      isBeforeJoin: false,
    ));
    expect(opened.backup!.contents.onlyInBackup, 214);
  });

  test('a clock can be given', () {
    final time = DateTime(2026, 12, 22, 9);

    expect(SampleStores(now: () => time).now(), time);
  });

  test('full has the history, plans and folders', () {
    final stores = SampleStores();

    expect(stores.history.workouts, hasLength(51));
    expect(stores.plans.plans, hasLength(8));
    expect(stores.plans.folders.map((f) => f.name), ['Travel', 'Short days']);
    expect(stores.session.current, isNull);
  });

  test('empty has a profile only', () {
    final stores = SampleStores(variant: SampleVariant.empty);

    expect(stores.history.workouts, isEmpty);
    expect(stores.plans.plans, isEmpty);
    expect(stores.insights.doneThisWeek, 0);
    expect(stores.insights.suggestions(), isEmpty);
  });

  test('first day has workouts to start and no history', () {
    final stores = SampleStores(variant: SampleVariant.firstDay);

    expect(stores.plans.plans.map((p) => p.name), [
      'Push day',
      'Pull day',
      'Leg day',
    ]);
    expect(stores.history.workouts, isEmpty);
  });

  test('first week has three workouts and nothing to compare', () {
    final stores = SampleStores(variant: SampleVariant.firstWeek);
    final volume = stores.insights.volume(Timeframe.days7);

    expect(stores.history.workouts, hasLength(3));
    expect(volume.total.value, 377);
    expect(volume.total.verdict, UsualVerdict.noComparison);
    expect(stores.insights.strength(Timeframe.days7).gainPercent, isNull);
    expect(
      stores.insights.strength(Timeframe.days7).musclesWithData,
      isNot(contains(Muscle.triceps)),
    );
    expect(
      stores.insights.bodyWeight(Timeframe.days7).changeKg,
      closeTo(.3, .001),
    );
  });

  test('running is a Push day with 5 of 13 sets and 1:12 of rest', () {
    final time = DateTime(2026, 12, 22, 18);
    final stores = SampleStores(
      variant: SampleVariant.running,
      now: () => time,
    );
    final workout = stores.session.current!;
    final sets = workout.exercises.expand((e) => e.sets);
    final current = workout.exercises.firstWhere(
      (e) => e.id == workout.currentExerciseId,
    );

    expect(workout.name, 'Push day');
    expect(sets, hasLength(13));
    expect(sets.where((s) => s.logged != null), hasLength(5));
    expect(current.exercise.name, 'Overhead press');
    expect(current.sets.map((s) => s.last!.reps), [8, 7, 6]);
    expect(current.sets[1].planned.kg, 40);
    expect(
      stores.session.rest!.endsAt.difference(time),
      const Duration(seconds: 72),
    );
    expect(
      time.difference(workout.startedAt),
      const Duration(minutes: 18, seconds: 44),
    );
  });

  test('the running Push day knows its plan', () {
    final stores = SampleStores(variant: SampleVariant.running);

    expect(
      stores.session.trace!.holders,
      hasLength(stores.session.current!.exercises.length),
    );
  });

  test('finishing the running Push day gives the numbers of finish', () async {
    final stores = SampleStores(variant: SampleVariant.running);
    final session = stores.session;
    Future<void> log(int exercise, List<int> reps, double kg) async {
      final id = session.current!.exercises[exercise].id;
      for (final count in reps) {
        await session.logSet(id, SetEntry.strength(reps: count, kg: kg));
      }
    }

    await log(1, [8, 7], 40);
    await log(2, [10, 9, 9], 22);
    await log(3, [12, 12, 12], 10);
    final workout = await session.finish(const FinishDetails(minutes: 48));
    final summary = stores.insights.summary(workout);

    expect(workout.setCount, 13);
    expect(workout.totalKg.round(), 3834);
    expect(summary.changes.map((c) => (c.kg, c.reps)), [
      (2.5, 0),
      (0, 2),
      (0, 0),
      (0, 2),
    ]);
    expect(summary.newBests.single.kg, 62.5);
    expect(summary.doneThisWeek, 2);
    expect(summary.comparedWith!.day, 16);
    expect(stores.history.workouts.first.id, workout.id);
    expect(stores.plans.plans.first.lastDone, workout.startedAt);
  });

  test('every command of the failing variant throws', () async {
    final stores = SampleStores(variant: SampleVariant.failing);
    final session = stores.session;
    final exercise = stores.exercises.all.first;
    final plan = stores.plans.plans.first;
    final workout = stores.history.workouts.first;
    final running = session.current!.exercises.first;
    const entry = SetEntry.strength(reps: 1, kg: 1);
    const draft = OwnExerciseDraft(name: 'Zercher squat');
    final commands = <Future<Object?> Function()>[
      () => stores.profile.save(const Profile(name: 'Sam')),
      () => stores.profile.saveBodyWeight(70),
      () => stores.exercises.create(draft),
      () => stores.exercises.update(exercise.id, draft),
      () => stores.exercises.delete(exercise.id),
      () => stores.plans.savePlan(plan),
      () => stores.plans.duplicatePlan(plan.id),
      () => stores.plans.deletePlan(plan.id),
      () => stores.plans.addStarter(StarterPlan.fullBody),
      () => stores.plans.createFolder('a'),
      () => stores.plans.renameFolder('travel', 'a'),
      () => stores.plans.removeFolder('travel'),
      () => session.start(plan),
      session.startEmpty,
      () => session.repeat(workout),
      () => session.selectExercise(running.id),
      () => session.logSet(running.id, entry),
      () => session.correctSet(running.id, running.sets.first.id, entry),
      () => session.addSet(running.id),
      () => session.addExercise(exercise),
      () => session.swapExercise(running.id, exercise),
      () => session.removeExercise(running.id),
      () => session.startCardio(running.id),
      session.pauseCardio,
      () => session.finish(const FinishDetails(minutes: 1)),
      session.discard,
      () => stores.history.correctSets(workout.id, 'x', const [entry]),
      () => stores.history.saveMood(workout.id, mood: 1),
      () => stores.history.delete(workout.id),
      stores.backup.save,
      stores.backup.restore,
    ];

    for (final command in commands) {
      await expectLater(command(), throwsA(isA<SampleFailure>()));
    }
    expect(session.extendRest, throwsA(isA<SampleFailure>()));
    expect(session.skipRest, throwsA(isA<SampleFailure>()));
    expect(const SampleFailure().toString(), contains('set to fail'));
  });
}
