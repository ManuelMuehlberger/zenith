import 'dart:convert';

import '../domain/history.dart';
import '../domain/insights.dart';
import '../domain/muscle.dart';
import '../domain/stores.dart';
import 'sample_insights_json.dart';
import 'sample_library_stores.dart';
import 'sample_overview.dart';
import 'sample_strength.dart';

/// Stands in until the calculations exist. Usual amounts, verdicts and gains
/// come from expected_insights.json and only fit the whole sample history
/// ([hasExpected]). Everything else is simply counted.
// policy: allow-public-api one of the sample stores.
class SampleInsightsReader extends SampleStore implements InsightsReader {
  SampleInsightsReader(super.data, {required this.hasExpected});

  final bool hasExpected;

  static final Map<String, dynamic> _frames =
      (jsonDecode(sampleInsightsJson) as Map<String, dynamic>)['frames']
          as Map<String, dynamic>;

  Map<String, dynamic>? _expected(Timeframe frame) =>
      hasExpected ? _frames[frame.short] as Map<String, dynamic> : null;

  @override
  VolumeReport volume(
    Timeframe frame, {
    VolumeUnit unit = VolumeUnit.sets,
    Muscle? muscle,
    int? block,
  }) => sampleVolume(
    data,
    _expected(frame),
    frame: frame,
    unit: unit,
    muscle: muscle,
    block: block,
  );

  @override
  StrengthReport strength(Timeframe frame, {Muscle? muscle}) =>
      sampleStrength(data, _expected(frame), frame: frame, muscle: muscle);

  @override
  ExerciseReport exercise(String exerciseId, Timeframe frame) =>
      sampleExercise(data, exerciseId, frame);

  @override
  BodyWeightReport bodyWeight(Timeframe frame) => sampleBodyWeight(data, frame);

  @override
  WorkoutTimeReport workoutTime() => sampleWorkoutTime(data);

  @override
  WorkoutSummary summary(PastWorkout workout) => sampleSummary(data, workout);

  @override
  List<WorkoutSuggestion> suggestions() =>
      sampleSuggestions(data, SamplePlanStore(data).plans);

  @override
  AchievementReport achievements() => sampleAchievements(data);

  @override
  int get doneThisWeek => sampleDoneThisWeek(data.history, data.today);
}
