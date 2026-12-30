import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/data/real_stores.dart';
import 'package:zenith/domain/calculations_gold.dart';
import 'package:zenith/domain/calculations_overview.dart';
import 'package:zenith/domain/calculations_strength.dart';
import 'package:zenith/domain/calculations_volume.dart';
import 'package:zenith/domain/cover.dart';
import 'package:zenith/domain/exercise.dart';
import 'package:zenith/domain/insights.dart';
import 'package:zenith/domain/muscle.dart';
import 'package:zenith/domain/plan.dart';
import 'package:zenith/domain/profile.dart';
import 'package:zenith/models/workout.dart';
import 'package:zenith/services/dao/workout_dao.dart';

import '../helpers/sample_history.dart';
import '../helpers/test_database.dart';
import 'store_fixtures.dart';

/// Writes the sample history into the database: own exercises with the muscles
/// of the sample, one plan per workout name, and every workout with its sets.
Future<void> _write(RealStores stores, SampleHistory sample) async {
  await saveProfile(
    stores,
    profile: Profile(name: 'Alex', weeklyGoal: sample.weeklyGoal),
  );
  final ids = <String, String>{};
  for (final exercise in sample.exercises.values) {
    final created = await stores.exercises.create(
      OwnExerciseDraft(
        name: exercise.name,
        main: exercise.main,
        helpers: exercise.helpers,
        equipment: exercise.equipment,
      ),
    );
    ids[exercise.name] = created.id;
  }
  final plans = <String, String>{};
  for (final plan in _plansOf(sample)) {
    plans[plan.name] = (await savedPlan(
      stores,
      plan.name,
      slugs: [for (final e in plan.exercises) ids[e.exercise.name]!],
    )).id;
  }
  for (final workout in sample.workouts) {
    final id = workout.id;
    await WorkoutDao().saveWithExercises(
      completedWorkout(
        workout.startedAt,
        id: id,
        name: workout.name,
        exercises: [
          for (final (index, e) in workout.exercises.indexed)
            exerciseWith(
              [for (final set in e.sets) done(set.reps, set.kg)],
              slug: ids[e.exercise.name]!,
              workoutId: id,
            ).copyWith(orderIndex: index),
        ],
      ).copyWith(
        status: WorkoutStatus.completed,
        completedAt: workout.startedAt.add(Duration(minutes: workout.minutes)),
        templateId: plans[workout.name],
        mood: workout.mood,
      ),
    );
  }
  for (final entry in sample.bodyWeight) {
    testTime = entry.date;
    await stores.profile.saveBodyWeight(entry.kg);
  }
  testTime = DateTime(2026, 12, 22, 18);
  await stores.load();
}

/// The plans of the sample, with the exercises of their first workout.
List<WorkoutPlan> _plansOf(SampleHistory sample) => [
  for (final name in {for (final w in sample.workouts) w.name})
    WorkoutPlan(
      id: slug(name),
      name: name,
      style: CoverStyle.mosaic,
      color: CoverColor.orange,
      exercises: [
        for (final e
            in sample.workouts.firstWhere((w) => w.name == name).exercises)
          PlannedExercise(
            id: e.id,
            exercise: e.exercise,
            sets: e.sets,
            restSeconds: 120,
          ),
      ],
    ),
];

// The reports as plain values, without ids, which differ.

Object _volume(VolumeReport r) => [
  for (final a in [r.total, ...r.byMuscle.values])
    [a.value, a.verdict, a.usual?.low, a.usual?.high],
  for (final a in r.byPart.values) a.value,
  for (final b in r.blocks) [b.from, b.to, b.value, b.inFrame],
  for (final e in r.exercises) [e.exercise.name, e.reps, e.kg, e.helps],
];

Object _points(List<StrengthPoint> points) => [
  for (final p in points) [p.date, p.percent],
];

Object _strength(StrengthReport r) => [
  r.gainPercent,
  r.musclesWithData.map((m) => m.name).toList()..sort(),
  _points(r.together),
  for (final e in r.exercises)
    [e.exercise.name, e.fromKg, e.toKg, e.gainPercent, _points(e.points)],
];

Object _exercise(ExerciseReport r) => [
  r.exercise.name,
  r.gainKg,
  r.bestKg,
  for (final s in r.sessions)
    [s.workout.startedAt, s.best.kg, s.best.reps, s.oneRepMaxKg, s.inFrame],
];

Object _summary(WorkoutSummary s) => [
  s.doneThisWeek,
  s.comparedWith,
  for (final c in s.changes)
    [c.exercise.exercise.name, c.kg, c.reps, c.isFirstTime],
  for (final b in s.newBests) [b.exercise.name, b.kg, b.previousKg, b.date],
];

Object _achievements(AchievementReport r) => [
  for (final b in r.records) [b.exercise.name, b.kg, b.previousKg, b.date],
  for (final m in [...r.weeksInARow, ...r.workouts])
    [m.target, m.current, m.reachedOn],
  r.newBestCount,
  for (final b in r.records) b.count,
  for (final m in r.weightLifted) [m.target, m.current, m.reachedOn],
  for (final m in r.timesBodyWeight)
    [m.factor, m.reachedOn, m.exercise?.name, m.kg, m.neededKg],
];

Object _gold(List<GoldMoment> moments) => [
  for (final m in moments)
    [m.kind, m.day, m.number, m.exercise?.name, m.gainPercent?.round()],
];

void main() {
  useTestDatabase();

  test('keeps the rings until the data changes', () async {
    final stores = await openStores();
    final insights = stores.insights;
    final before = insights.rings();
    expect(identical(insights.rings(), before), isTrue);
    expect(before.exercises, isEmpty);

    await _write(stores, SampleHistory.load());

    final after = insights.rings();
    expect(identical(after, before), isFalse);
    expect(after.muscles.where((m) => m.trained), isNotEmpty);
  });

  test('the database gives the insights of the pure functions', () async {
    final sample = SampleHistory.load();
    final stores = await openStores();
    await _write(stores, sample);
    final insights = stores.insights;
    final history = sample.workouts;
    final today = sample.today;

    expect(stores.history.workouts, hasLength(history.length));
    for (final frame in Timeframe.values) {
      for (final unit in VolumeUnit.values) {
        for (final muscle in [null, Muscle.back, Muscle.shoulders]) {
          expect(
            _volume(insights.volume(frame, unit: unit, muscle: muscle)),
            _volume(
              volumeReport(
                history,
                today: today,
                frame: frame,
                unit: unit,
                muscle: muscle,
              ),
            ),
          );
        }
      }
      expect(
        _strength(insights.strength(frame)),
        _strength(strengthReport(history, today: today, frame: frame)),
      );
      for (final exercise in sample.exercises.values) {
        final own = stores.exercises.all.firstWhere(
          (e) => e.name == exercise.name,
        );
        expect(
          _exercise(insights.exercise(own.id, frame)),
          _exercise(
            exerciseReport(
              history,
              exercise.id,
              today: today,
              frame: frame,
              exercise: exercise,
            ),
          ),
        );
      }
      final weight = insights.bodyWeight(frame);
      final known = bodyWeightReport(
        sample.bodyWeight,
        today: today,
        frame: frame,
      );
      expect(
        weight.entries.map((e) => e.date),
        sample.bodyWeight.map((e) => e.date),
      );
      expect(
        (weight.latestKg, weight.changeKg, weight.changeSince),
        (known.latestKg, known.changeKg, known.changeSince),
      );
    }

    final time = insights.workoutTime();
    final knownTime = workoutTimeReport(history, today: today);
    expect(
      (time.totalWorkouts, time.perWeek, time.averageMinutes),
      (51, 2.8, 54),
    );
    expect(time.minutesByWeek, knownTime.minutesByWeek);
    expect(time.averageByName, knownTime.averageByName);
    for (var i = 0; i < 5; i++) {
      expect(
        _summary(insights.summary(stores.history.workouts[i])),
        _summary(workoutSummary(history, history[history.length - 1 - i])),
      );
    }
    expect(
      _achievements(insights.achievements()),
      _achievements(
        achievementReport(
          history,
          today: today,
          weeklyGoal: sample.weeklyGoal,
          bodyWeights: sample.bodyWeight,
        ),
      ),
    );
    expect(
      _gold(insights.goldMoments()),
      _gold(goldMoments(history, bodyWeights: sample.bodyWeight, today: today)),
    );
    expect(insights.goldMoments(), same(insights.goldMoments()));
    expect(
      [
        for (final s in insights.suggestions())
          (s.plan.name, s.restedMuscles.join()),
      ],
      [
        for (final s in workoutSuggestions(
          _plansOf(sample),
          history,
          today: today,
        ))
          (s.plan.name, s.restedMuscles.join()),
      ],
    );
  });

  test('results are kept until a source or the day changes', () async {
    final stores = await openStores();
    await writeWorkout(stores, 'a', DateTime(2026, 12, 22, 9));
    final first = stores.insights.strength(Timeframe.days7);
    final workout = stores.history.workouts.single;

    expect(stores.insights.strength(Timeframe.days7), same(first));
    expect(stores.insights.summary(workout).doneThisWeek, 1);
    expect(stores.insights.doneThisWeek, 1);
    final volume = stores.insights.volume(Timeframe.days7);
    expect(volume.total.value, 8);

    testTime = DateTime(2026, 12, 29, 9);
    expect(stores.insights.strength(Timeframe.days7), isNot(same(first)));
    expect(stores.insights.volume(Timeframe.days7).total.value, 0);
    expect(stores.insights.doneThisWeek, 0);

    testTime = DateTime(2026, 12, 22, 18);
    await stores.history.delete('a');
    expect(stores.insights.volume(Timeframe.days7).total.value, 0);
    expect(stores.insights.achievements().workouts.single.current, 0);
  });

  test('pull-ups count the body weight once there is one', () async {
    final stores = await openStores();
    testTime = DateTime(2026, 12, 22, 18);
    for (final (id, day, kg) in [('a', 15, 5.0), ('b', 22, 10.0)]) {
      await writeWorkout(
        stores,
        id,
        DateTime(2026, 12, day, 9),
        exercises: [
          exerciseWith([done(6, kg)], slug: 'pull-up', workoutId: id),
        ],
      );
    }
    ExerciseStrength pullUp() =>
        stores.insights.strength(Timeframe.days7).exercises.single;
    ExerciseReport page() =>
        stores.insights.exercise('pull-up', Timeframe.days7);
    expect((pullUp().withBody, pullUp().toKg), (false, 12));
    expect(pullUp().gainPercent, closeTo(100, 0.001));
    expect(page().withBody, isFalse);

    await saveProfile(stores);
    await stores.profile.saveBodyWeight(75);

    expect((pullUp().withBody, pullUp().toKg), (true, 102));
    expect(pullUp().gainPercent, closeTo(6.25, 0.001));
    expect(page().sessions.last.oneRepMaxKg, 102);
    expect(page().gainKg, closeTo(6, 0.001));
  });

  test('everything lifted since the first workout is kept too', () async {
    final stores = await openStores();
    await writeWorkout(stores, 'a', DateTime(2026, 11, 3, 9));
    await writeWorkout(stores, 'b', DateTime(2026, 12, 22, 9));

    final first = stores.insights.lifetime();

    expect((first.workouts, first.periods.length), (2, 2));
    expect(first.first, DateTime(2026, 11, 3));
    expect(stores.insights.lifetime(), same(first));
    await stores.history.delete('a');
    expect(stores.insights.lifetime().workouts, 1);
  });

  test('a changed goal and a renamed exercise show at once', () async {
    final stores = await openStores();
    final own = await stores.exercises.create(
      const OwnExerciseDraft(name: 'Carry', main: Muscle.core),
    );
    await writeWorkout(
      stores,
      'a',
      DateTime(2026, 12, 21),
      exercises: [
        exerciseWith([done(8, 20)], slug: own.id, workoutId: 'a'),
      ],
    );
    expect(stores.insights.achievements().weeksInARow.first.current, 0);
    expect(stores.insights.strength(Timeframe.days7).exercises, hasLength(1));

    await saveProfile(
      stores,
      profile: const Profile(name: 'Alex', weeklyGoal: 1),
    );
    await stores.exercises.update(
      own.id,
      const OwnExerciseDraft(name: 'Walk', main: Muscle.calves),
    );

    expect(stores.insights.achievements().weeksInARow.first.current, 1);
    final strength = stores.insights.strength(Timeframe.days7);
    expect(strength.exercises.single.exercise.name, 'Walk');
    expect(strength.musclesWithData, {Muscle.calves});
  });

  test('in lb weights count as equal when they are written the same', () async {
    final stores = await openStores();
    // 60 and 60.15 kg are both written as 132.5 lb, but as 60 and 60.25 kg.
    for (final (id, day, kg) in [('a', 15, 60.0), ('b', 22, 60.15)]) {
      await writeWorkout(
        stores,
        id,
        DateTime(2026, 12, day, 9),
        exercises: [
          exerciseWith([done(8, kg)], workoutId: id),
        ],
      );
    }
    expect(stores.insights.achievements().records, hasLength(1));

    await saveProfile(
      stores,
      profile: const Profile(name: 'Alex', unit: WeightUnit.lb),
    );

    expect(stores.insights.achievements().records, isEmpty);
    final latest = stores.history.workouts.first;
    expect(stores.insights.summary(latest).newBests, isEmpty);
    // A workout done as before is no jump.
    expect(stores.insights.jumpOf(latest), isNull);
  });

  test('a summary names the milestones of its workout', () async {
    final stores = await openStores();
    await writeWorkout(stores, 'a', DateTime(2026, 12, 22, 9));

    final reached = stores.insights
        .summary(stores.history.workouts.single)
        .milestones;

    expect(reached.workouts.single.target, 1);
    expect(reached.first, DateTime(2026, 12, 22, 9));
  });

  test('reads every time of a workout, also after its plan is gone', () async {
    final stores = await openStores();
    final plan = await savedPlan(stores, 'Push day');
    await writeWorkout(stores, 'a', DateTime(2026, 12, 8), templateId: plan.id);
    await writeWorkout(
      stores,
      'b',
      DateTime(2026, 12, 15),
      templateId: plan.id,
    );

    final progress = stores.insights.workoutProgress(plan.id)!;
    expect(progress.name, 'Push day');
    expect(progress.times.map((t) => t.id), ['a', 'b']);
    expect(stores.insights.workoutProgress(plan.id), same(progress));
    expect(stores.insights.workoutProgress('nothing'), isNull);
    expect(stores.insights.workoutProgress('nothing'), isNull);

    await stores.plans.deletePlan(plan.id);

    final kept = stores.insights.workoutProgress(plan.id)!;
    expect(kept.times, hasLength(2));
    // As it was last done.
    expect(kept.name, 'b');
  });

  test('has no best for an exercise that was never done', () async {
    final stores = await openStores();

    expect(stores.insights.bestOf('never'), isNull);
  });

  test('keeps the report of a part apart from that of its muscle', () async {
    final stores = await openStores();

    final back = stores.insights.volume(Timeframe.days7, muscle: Muscle.back);
    final lats = stores.insights.volume(
      Timeframe.days7,
      muscle: Muscle.back,
      part: MusclePart.lats,
    );

    expect(lats.part, MusclePart.lats);
    expect(lats, isNot(same(back)));
  });
}
