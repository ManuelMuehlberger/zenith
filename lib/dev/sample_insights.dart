import '../domain/calculations_gold.dart' as gold;
import '../domain/calculations_lifetime.dart';
import '../domain/calculations_overview.dart';
import '../domain/calculations_progress.dart';
import '../domain/calculations_records.dart';
import '../domain/calculations_strength.dart';
import '../domain/calculations_volume.dart';
import '../domain/calendar.dart';
import '../domain/history.dart';
import '../domain/insights.dart';
import '../domain/muscle.dart';
import '../domain/profile.dart';
import '../domain/stores.dart';
import '../domain/strength_rings.dart';
import 'sample_library_stores.dart';

/// The real calculations over the sample data.
// policy: allow-public-api one of the sample stores.
class SampleInsightsReader extends SampleStore implements InsightsReader {
  SampleInsightsReader(super.data);

  WeightUnit get _unit => data.profile?.unit ?? WeightUnit.kg;

  @override
  VolumeReport volume(
    Timeframe frame, {
    VolumeUnit unit = VolumeUnit.reps,
    Muscle? muscle,
    MusclePart? part,
    int? block,
  }) => volumeReport(
    data.history,
    today: data.today,
    frame: frame,
    unit: unit,
    muscle: muscle,
    part: part,
    block: block,
    weightUnit: _unit,
  );

  @override
  StrengthReport strength(Timeframe frame, {Muscle? muscle}) => strengthReport(
    data.history,
    today: data.today,
    frame: frame,
    muscle: muscle,
    bodyWeights: data.bodyWeights,
  );

  @override
  StrengthRings rings() => strengthRings(
    strength(Timeframe.all),
    today: data.today,
    newBests: achievements().newBests,
    gold: goldMoments(),
    trained: {
      for (final e in volume(Timeframe.days7).exercises) ?e.exercise.main,
    },
  );

  @override
  ExerciseReport exercise(String exerciseId, Timeframe frame) => exerciseReport(
    data.history,
    exerciseId,
    today: data.today,
    frame: frame,
    exercise: data.exercises.where((e) => e.id == exerciseId).firstOrNull,
    bodyWeights: data.bodyWeights,
  );

  @override
  BodyWeightReport bodyWeight(Timeframe frame) =>
      bodyWeightReport(data.bodyWeights, today: data.today, frame: frame);

  @override
  LifetimeReport lifetime() => lifetimeReport(data.history, today: data.today);

  @override
  WorkoutTimeReport workoutTime() =>
      workoutTimeReport(data.history, today: data.today);

  @override
  WorkoutSummary summary(PastWorkout workout) => workoutSummary(
    data.history,
    workout,
    unit: _unit,
    weeklyGoal: data.profile?.weeklyGoal ?? 3,
    bodyWeights: data.bodyWeights,
  );

  @override
  List<WorkoutSuggestion> suggestions() => workoutSuggestions(
    SamplePlanStore(data).plans,
    data.history,
    today: data.today,
  );

  @override
  ExerciseBest? bestOf(String exerciseId) =>
      exerciseBest(data.history, exerciseId, unit: _unit);

  @override
  AchievementReport achievements() => achievementReport(
    data.history,
    today: data.today,
    weeklyGoal: data.profile?.weeklyGoal ?? 3,
    bodyWeights: data.bodyWeights,
    unit: _unit,
  );

  @override
  List<GoldMoment> goldMoments() => gold.goldMoments(
    data.history,
    bodyWeights: data.bodyWeights,
    today: data.today,
  );

  @override
  ({GoldMoment moment, int exercise, int set})? jumpOf(PastWorkout workout) =>
      gold.greatJumpOf(
        data.history,
        workout,
        bodyWeights: data.bodyWeights,
        today: data.today,
      );

  @override
  WorkoutProgress? workoutProgress(String planId) => progressOfWorkout(
    data.history,
    planId,
    today: data.today,
    plan: data.plans.where((plan) => plan.id == planId).firstOrNull,
    unit: _unit,
  );

  @override
  int get doneThisWeek => data.history
      .where(
        (workout) =>
            mondayOf(workout.startedAt) == mondayOf(data.today) &&
            daysBetween(workout.startedAt, data.today) >= 0,
      )
      .length;
}
