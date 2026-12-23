import 'history.dart';
import 'insights.dart';
import 'plan.dart';

// Stubs from F1, filled in by D4. Pure functions, no clock and no store.

WorkoutTimeReport workoutTimeReport(
  List<PastWorkout> history, {
  required DateTime today,
}) => throw UnimplementedError();

BodyWeightReport bodyWeightReport(
  List<BodyWeightEntry> entries, {
  required DateTime today,
  required Timeframe frame,
}) => throw UnimplementedError();

List<WorkoutSuggestion> workoutSuggestions(
  List<WorkoutPlan> plans,
  List<PastWorkout> history, {
  required DateTime today,
}) => throw UnimplementedError();
