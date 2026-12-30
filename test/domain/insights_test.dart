import '../helpers/progress_fixtures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/cover.dart';
import 'package:zenith/domain/exercise.dart';
import 'package:zenith/domain/history.dart';
import 'package:zenith/domain/insights.dart';
import 'package:zenith/domain/muscle.dart';
import 'package:zenith/domain/plan.dart';

void main() {
  final exercise = ExerciseInfo(
    id: 'bench',
    name: 'Bench press',
    kind: ExerciseKind.strength,
    equipment: Equipment.barbell,
  );
  final date = DateTime(2026, 12, 22);
  final workout = PastWorkout(
    id: 'w',
    name: 'Push day',
    style: CoverStyle.mosaic,
    color: CoverColor.orange,
    startedAt: date,
    minutes: 52,
    exercises: const [],
  );

  test('timeframes count rolling blocks of 7 days', () {
    expect(Timeframe.values.map((frame) => frame.blocks), [1, 4, 26, 0]);
    expect(Timeframe.weeks4.label, '4 weeks');
    expect(Timeframe.weeks4.short, '4w');
  });

  test('a long volume graph starts with the first trained block', () {
    VolumeReport report(int trained, {int blocks = 26}) => VolumeReport(
      unit: VolumeUnit.reps,
      total: const VolumeAmount(value: 0, verdict: UsualVerdict.noComparison),
      byMuscle: const {},
      blocks: [
        for (var i = 0; i < blocks; i++)
          VolumeBlock(
            from: DateTime(2026),
            to: DateTime(2026),
            value: 0,
            inFrame: true,
          ),
      ],
      muscleBlocks: {
        Muscle.core: [for (var i = 0; i < blocks; i++) i < trained ? 0 : 1],
      },
      exercises: const [],
    );

    expect(report(5).firstBar, 5);
    // Never fewer than 18 bars, and never more than there are.
    expect(report(20).firstBar, 8);
    expect(report(20, blocks: 10).firstBar, 0);
  });

  test('reports of volume and strength hold their values', () {
    final amount = VolumeAmount(
      value: 3,
      usual: UsualRange(2, 4),
      verdict: UsualVerdict.usual,
    );
    final volume = VolumeReport(
      unit: VolumeUnit.reps,
      total: amount,
      byMuscle: {},
      blocks: [VolumeBlock(from: date, to: date, value: 3, inFrame: true)],
      exercises: [
        ExerciseVolume(exercise: exercise, reps: 24, kg: 1440, helps: false),
      ],
    );
    final strength = StrengthReport(
      exercises: [
        ExerciseStrength(
          exercise: exercise,
          points: [StrengthPoint(date: date, percent: 0)],
          firstKg: 70,
          fromKg: 70,
          toKg: 76,
          gainPercent: null,
        ),
      ],
      together: [],
      musclesWithData: {},
    );
    final report = ExerciseReport(
      exercise: exercise,
      sessions: [
        ExerciseSession(
          workout: workout,
          sets: [],
          best: SetEntry(),
          oneRepMaxKg: 0,
          inFrame: true,
        ),
      ],
    );

    expect(volume.total.usual?.high, 4);
    expect(strength.gainPercent, isNull);
    expect(report.bestKg, isNull);
    expect(
      (report.withBody, strength.exercises.single.withBody),
      (false, false),
    );
    expect(report.sessions.single.hadWeight, isFalse);
    expect(report.sessions.single.bodyKg, 0);
  });

  test('reports of the overview hold their values', () {
    final weight = BodyWeightReport(
      entries: [BodyWeightEntry(date: date, kg: 78.4)],
    );
    final time = WorkoutTimeReport(
      totalWorkouts: 1,
      perWeek: 1,
      averageMinutes: 52,
      recentWorkouts: 1,
      recentMinutes: 52,
      minutesByWeek: [52],
      averageByName: {'Push day': 52},
    );
    final change = ExerciseChange(
      exercise: PastExercise(id: 'e', exercise: exercise, sets: []),
      sets: [],
      previousKg: 60,
    );
    final best = NewBest(
      exercise: exercise,
      kg: 62.5,
      previousKg: 60,
      date: date,
      count: 1,
    );
    final summary = WorkoutSummary(
      workout: workout,
      changes: [change],
      newBests: [best],
      doneThisWeek: 1,
    );
    final suggestion = WorkoutSuggestion(
      plan: WorkoutPlan(
        id: 'p',
        name: 'Push day',
        style: CoverStyle.mosaic,
        color: CoverColor.orange,
      ),
    );
    final achievements = AchievementReport(
      newBests: const [],
      records: [best],
      weeksInARow: [Milestone(target: 3, current: 1)],
      workouts: [],
      newBestCount: 1,
      timesBodyWeight: [BodyWeightMilestone(factor: 0.5)],
      weightLifted: [],
    );
    final gold = GoldMoment(kind: GoldKind.years, day: date, number: 1);

    expect(weight.changeKg, isNull);
    expect(time.averageByName.values.single, 52);
    expect(summary.changes.single.isFirstTime, isFalse);
    expect(summary.changes.single.previousKg, 60);
    expect(suggestion.restedMuscles, isEmpty);
    expect(achievements.weeksInARow.single.reachedOn, isNull);
    expect(achievements.timesBodyWeight.single.needsBodyWeight, isFalse);
    expect(gold.workoutId, isNull);
  });

  test('the bars of a workout are kg, without any weight sets', () {
    WorkoutProgress of(double kg) => WorkoutProgress(
      planId: 'mixed',
      name: 'Mixed day',
      cover: const CoverSpec(
        style: CoverStyle.mosaic,
        color: CoverColor.orange,
      ),
      times: [
        timeOf(DateTime(2026, 12, 1), {
          bench: lifted(kg, [8, 8]),
        }),
      ],
      exercises: const {
        'bench': ExerciseProgress(
          exercise: bench,
          measure: ProgressMeasure.weight,
          entries: [null],
        ),
      },
    );

    expect(of(10).bars, [160]);
    expect(of(0).bars, [2]);
    expect(of(10).rowsAt(0).single.exercise, bench);
  });

  test('a point of strength knows its sets, none unless told', () {
    final date = DateTime(2026, 12, 1);

    expect(StrengthPoint(date: date, percent: 0).sets, 0);
    expect(StrengthPoint(date: date, percent: 0, sets: 3).sets, 3);
  });

  test('a summary has no milestones unless told', () {
    const none = WorkoutMilestones();

    expect(none.workouts, isEmpty);
    expect(none.weeksInARow, isEmpty);
    expect(none.timesBodyWeight, isEmpty);
    expect(none.weightLifted, isEmpty);
    expect(none.first, isNull);
  });

  test('a best has its day and count', () {
    final best = ExerciseBest(kg: 60, date: DateTime(2026, 12, 9), count: 2);

    expect((best.kg, best.date.day, best.count), (60, 9, 2));
  });

  test('every muscle is in one layer of the mountain, forearms with arms', () {
    expect([
      for (final layer in MountainLayer.values) ...layer.muscles,
    ], unorderedEquals(Muscle.values));
    expect(MountainLayer.arms.muscles, contains(Muscle.forearms));
  });

  test('a volume report has no parts unless told', () {
    const report = VolumeReport(
      unit: VolumeUnit.reps,
      total: VolumeAmount(value: 0, verdict: UsualVerdict.noComparison),
      byMuscle: {},
      blocks: [],
      exercises: [],
    );

    expect(report.part, isNull);
    expect(report.byPart, isEmpty);
    expect(report.partBlocks, isEmpty);
    expect(report.ownByMuscle, isEmpty);
    expect(report.ownBlocks, isEmpty);
  });

  test('a strength report knows of no workouts unless told', () {
    const report = StrengthReport(
      exercises: [],
      together: [],
      musclesWithData: {},
    );

    expect(report.trained, isEmpty);
  });
}
