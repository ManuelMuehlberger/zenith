import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/domain/history.dart';
import 'package:zenith/domain/insights.dart';
import 'package:zenith/domain/muscle.dart';
import 'package:zenith/domain/plan.dart';
import 'package:zenith/domain/stores.dart';
import 'package:zenith/domain/strength_rings.dart';
import 'package:zenith/features/home/home_page.dart';
import 'package:zenith/ui/surfaces.dart';

import '../../helpers/redesign_checks.dart';

/// The day of the sample data.
final today = DateTime(2026, 12, 22, 18);

SampleStores sample([SampleVariant variant = SampleVariant.full]) =>
    SampleStores(variant: variant, now: () => today);

/// High enough that the whole page is built.
const tall = Size(390, 1400);

Future<void> pumpHome(
  WidgetTester tester,
  AppStores stores, {
  Size size = tall,
  double textScale = 1,
  bool calm = false,
}) async {
  await pumpZ(
    tester,
    const HomePage(),
    stores: stores,
    size: size,
    textScale: textScale,
    calm: calm,
  );
  await tester.pumpAndSettle();
}

/// Shows one part of the page on a night or plain page of its own.
Future<void> pumpPart(
  WidgetTester tester,
  Widget child, {
  Size size = tall,
  double textScale = 1,
}) => pumpZ(
  tester,
  ZPage(header: const SizedBox(), children: [child]),
  stores: sample(),
  size: size,
  textScale: textScale,
);

PastWorkout workoutAt(
  DateTime start, {
  String id = 'w',
  String name = 'Run',
  String? planId,
}) {
  final base = sample().history.workouts.first;
  return PastWorkout(
    id: id,
    name: name,
    style: base.style,
    color: base.color,
    planId: planId,
    startedAt: start,
    minutes: 40,
    exercises: base.exercises,
  );
}

/// Counts how often the page asks for its numbers.
class CountingInsights implements InsightsReader {
  CountingInsights(this.inner);
  final InsightsReader inner;
  int reads = 0;

  @override
  StrengthRings rings() => inner.rings();

  @override
  List<WorkoutSuggestion> suggestions() {
    reads++;
    return inner.suggestions();
  }

  @override
  int get doneThisWeek => inner.doneThisWeek;
  @override
  VolumeReport volume(
    Timeframe frame, {
    VolumeUnit unit = VolumeUnit.reps,
    Muscle? muscle,
    MusclePart? part,
    int? block,
  }) => inner.volume(frame, unit: unit, muscle: muscle, block: block);
  @override
  ExerciseBest? bestOf(String exerciseId) => inner.bestOf(exerciseId);
  @override
  AchievementReport achievements() => inner.achievements();
  @override
  List<GoldMoment> goldMoments() => inner.goldMoments();
  @override
  ({GoldMoment moment, int exercise, int set})? jumpOf(PastWorkout workout) =>
      inner.jumpOf(workout);
  @override
  StrengthReport strength(Timeframe frame, {Muscle? muscle}) =>
      inner.strength(frame, muscle: muscle);
  @override
  ExerciseReport exercise(String exerciseId, Timeframe frame) =>
      inner.exercise(exerciseId, frame);
  @override
  BodyWeightReport bodyWeight(Timeframe frame) => inner.bodyWeight(frame);
  @override
  LifetimeReport lifetime() => inner.lifetime();

  @override
  WorkoutTimeReport workoutTime() => inner.workoutTime();
  @override
  WorkoutSummary summary(PastWorkout workout) => inner.summary(workout);
  @override
  WorkoutProgress? workoutProgress(String planId) =>
      inner.workoutProgress(planId);
  @override
  void addListener(VoidCallback listener) => inner.addListener(listener);
  @override
  void removeListener(VoidCallback listener) => inner.removeListener(listener);
}

AppStores withInsights(AppStores stores, InsightsReader insights) => AppStores(
  profile: stores.profile,
  exercises: stores.exercises,
  plans: stores.plans,
  session: stores.session,
  history: stores.history,
  insights: insights,
  backup: stores.backup,
  now: stores.now,
);

WorkoutPlan renamed(WorkoutPlan plan, String name, {String? id}) => WorkoutPlan(
  id: id ?? plan.id,
  name: name,
  style: plan.style,
  color: plan.color,
  exercises: plan.exercises,
);
