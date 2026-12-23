import 'history.dart';
import 'insights.dart';
import 'muscle.dart';
import 'plan.dart';

// Stubs from F1, filled in by D3. Pure functions, no clock and no store.

/// kg × (1 + reps ÷ 30)
double oneRepMax(SetEntry set) => throw UnimplementedError();

StrengthReport strengthReport(
  List<PastWorkout> history, {
  required DateTime today,
  required Timeframe frame,
  Muscle? muscle,
}) => throw UnimplementedError();

ExerciseReport exerciseReport(
  List<PastWorkout> history,
  String exerciseId, {
  required DateTime today,
  required Timeframe frame,
}) => throw UnimplementedError();

WorkoutSummary workoutSummary(List<PastWorkout> history, PastWorkout workout) =>
    throw UnimplementedError();

AchievementReport achievementReport(
  List<PastWorkout> history, {
  required DateTime today,
  required int weeklyGoal,
}) => throw UnimplementedError();
