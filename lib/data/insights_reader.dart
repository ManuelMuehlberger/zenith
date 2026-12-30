import 'package:flutter/foundation.dart';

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
import 'exercise_store.dart';
import 'plan_store.dart';
import 'profile_store.dart';

/// The calculations over the real data. A result is computed when it is first
/// asked for and kept until a source or the day changes.
// policy: allow-public-api the InsightsReader of the real app.
class StoredInsightsReader extends ChangeNotifier implements InsightsReader {
  StoredInsightsReader({
    required this.history,
    required this.plans,
    required this.profile,
    required this.exercises,
    this.now = DateTime.now,
  }) {
    // The plan store also reports changes of history and exercises.
    plans.addListener(notifyListeners);
    profile.addListener(notifyListeners);
  }

  final HistoryStore history;
  final StoredPlanStore plans;
  final StoredProfileStore profile;
  final StoredExerciseStore exercises;
  final Clock now;

  final Map<Object, Object> _results = {};
  Object? _sources;

  WeightUnit get _unit => profile.profile?.unit ?? WeightUnit.kg;

  DateTime get _today {
    final time = now();
    return DateTime(time.year, time.month, time.day);
  }

  /// The lists and the profile are replaced on every change, so comparing them
  /// is enough and does not depend on who is told first.
  T _cached<T extends Object>(Object key, T Function() compute) {
    final sources = (history.workouts, plans.plans, profile.data, _today);
    if (sources != _sources) {
      _results.clear();
      _sources = sources;
    }
    // Not putIfAbsent: the rings ask for other results while they are made.
    return (_results[key] ??= compute()) as T;
  }

  @override
  VolumeReport volume(
    Timeframe frame, {
    VolumeUnit unit = VolumeUnit.reps,
    Muscle? muscle,
    MusclePart? part,
    int? block,
  }) => _cached(
    ('volume', frame, unit, muscle, part, block),
    () => volumeReport(
      history.workouts,
      today: _today,
      frame: frame,
      unit: unit,
      muscle: muscle,
      part: part,
      block: block,
      weightUnit: _unit,
    ),
  );

  @override
  StrengthReport strength(Timeframe frame, {Muscle? muscle}) => _cached(
    ('strength', frame, muscle),
    () => strengthReport(
      history.workouts,
      today: _today,
      frame: frame,
      muscle: muscle,
      bodyWeights: profile.bodyWeights,
    ),
  );

  @override
  StrengthRings rings() => _cached(
    'rings',
    () => strengthRings(
      strength(Timeframe.all),
      today: _today,
      newBests: achievements().newBests,
      gold: goldMoments(),
      trained: {
        for (final e in volume(Timeframe.days7).exercises) ?e.exercise.main,
      },
    ),
  );

  @override
  ExerciseReport exercise(String exerciseId, Timeframe frame) => _cached(
    ('exercise', exerciseId, frame),
    () => exerciseReport(
      history.workouts,
      exerciseId,
      today: _today,
      frame: frame,
      exercise: exercises.infoOf(exerciseId),
      bodyWeights: profile.bodyWeights,
    ),
  );

  @override
  BodyWeightReport bodyWeight(Timeframe frame) => _cached((
    'bodyWeight',
    frame,
  ), () => bodyWeightReport(profile.bodyWeights, today: _today, frame: frame));

  @override
  LifetimeReport lifetime() => _cached(
    'lifetime',
    () => lifetimeReport(history.workouts, today: _today),
  );

  @override
  WorkoutTimeReport workoutTime() => _cached(
    'workoutTime',
    () => workoutTimeReport(history.workouts, today: _today),
  );

  @override
  WorkoutSummary summary(PastWorkout workout) => _cached(
    ('summary', workout),
    () => workoutSummary(
      history.workouts,
      workout,
      unit: _unit,
      weeklyGoal: profile.profile?.weeklyGoal ?? 3,
      bodyWeights: profile.bodyWeights,
    ),
  );

  @override
  List<WorkoutSuggestion> suggestions() => _cached(
    'suggestions',
    () => List<WorkoutSuggestion>.unmodifiable(
      workoutSuggestions(plans.plans, history.workouts, today: _today),
    ),
  );

  @override
  ExerciseBest? bestOf(String exerciseId) =>
      // Null cannot be cached, so it is wrapped.
      _cached(
        ('best', exerciseId),
        () => (best: exerciseBest(history.workouts, exerciseId, unit: _unit)),
      ).best;

  @override
  AchievementReport achievements() => _cached(
    'achievements',
    () => achievementReport(
      history.workouts,
      today: _today,
      weeklyGoal: profile.profile?.weeklyGoal ?? 3,
      bodyWeights: profile.bodyWeights,
      unit: _unit,
    ),
  );

  @override
  List<GoldMoment> goldMoments() => _cached(
    'gold',
    () => gold.goldMoments(
      history.workouts,
      bodyWeights: profile.bodyWeights,
      today: _today,
    ),
  );

  // Not kept: the running workout is another one with every call.
  @override
  ({GoldMoment moment, int exercise, int set})? jumpOf(PastWorkout workout) =>
      gold.greatJumpOf(
        history.workouts,
        workout,
        bodyWeights: profile.bodyWeights,
        today: _today,
      );

  @override
  WorkoutProgress? workoutProgress(String planId) {
    // Null cannot be cached, so it is wrapped.
    return _cached(
      ('progress', planId),
      () => (
        report: progressOfWorkout(
          history.workouts,
          planId,
          today: _today,
          plan: plans.plans.where((plan) => plan.id == planId).firstOrNull,
          unit: _unit,
        ),
      ),
    ).report;
  }

  @override
  int get doneThisWeek {
    final today = _today;
    final monday = mondayOf(today);
    return history.workouts
        .where(
          (workout) =>
              mondayOf(workout.startedAt) == monday &&
              daysBetween(workout.startedAt, today) >= 0,
        )
        .length;
  }

  @override
  void dispose() {
    plans.removeListener(notifyListeners);
    profile.removeListener(notifyListeners);
    super.dispose();
  }
}
