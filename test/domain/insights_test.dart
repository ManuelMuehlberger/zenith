import '../helpers/progress_fixtures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/cover.dart';
import 'package:zenith/domain/exercise.dart';
import 'package:zenith/domain/history.dart';
import 'package:zenith/domain/insights.dart';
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
    expect(Timeframe.values.map((frame) => frame.blocks), [1, 4, 26]);
    expect(Timeframe.weeks4.label, '4 weeks');
    expect(Timeframe.weeks4.short, '4w');
  });

  test('reports of volume and strength hold their values', () {
    final amount = VolumeAmount(
      value: 3,
      usual: UsualRange(2, 4),
      verdict: UsualVerdict.usual,
    );
    final volume = VolumeReport(
      unit: VolumeUnit.sets,
      total: amount,
      byMuscle: {},
      blocks: [VolumeBlock(from: date, to: date, value: 3, inFrame: true)],
      exercises: [
        ExerciseVolume(exercise: exercise, sets: 3, kg: 1440, helps: false),
      ],
    );
    final strength = StrengthReport(
      exercises: [
        ExerciseStrength(
          exercise: exercise,
          points: [StrengthPoint(date: date, percent: 0)],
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
      records: [best],
      weeksInARow: [Milestone(target: 3, current: 1)],
      workouts: [],
    );

    expect(weight.changeKg, isNull);
    expect(time.averageByName.values.single, 52);
    expect(summary.changes.single.isFirstTime, isFalse);
    expect(summary.changes.single.previousKg, 60);
    expect(suggestion.restedMuscles, isEmpty);
    expect(achievements.weeksInARow.single.reachedOn, isNull);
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
}
