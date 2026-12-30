import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/app/app_state.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/domain/calculations_overview.dart';
import 'package:zenith/domain/exercise.dart';
import 'package:zenith/domain/history.dart';
import 'package:zenith/domain/insights.dart';
import 'package:zenith/domain/muscle.dart';
import 'package:zenith/domain/plan.dart';
import 'package:zenith/domain/profile.dart';
import 'package:zenith/domain/session.dart';
import 'package:zenith/domain/stores.dart';
import 'package:zenith/domain/strength_rings.dart';
import 'package:zenith/features/insights/insights_data.dart';
import 'package:zenith/features/insights/insights_page.dart';

import '../../helpers/redesign_checks.dart';

final sampleDay = DateTime(2026, 12, 22, 18);

SampleStores sampleStores([
  SampleVariant variant = SampleVariant.full,
  DateTime? now,
]) => SampleStores(variant: variant, now: () => now ?? sampleDay);

InsightsData read([Timeframe frame = Timeframe.days7, AppStores? stores]) =>
    InsightsData.read(stores ?? sampleStores(), frame);

/// The sample reader, which counts its reads and can be told what to say.
class FakeInsights implements InsightsReader {
  FakeInsights(this.real);
  final InsightsReader real;

  /// The muscles with less volume than usual, instead of the real ones.
  List<Muscle>? less;
  var noBodyWeight = false;

  /// The entries of the body weight, instead of the real ones.
  List<BodyWeightEntry>? weights;
  var reads = 0;

  /// The rings, instead of the real ones.
  StrengthRings? ringsShown;

  @override
  StrengthRings rings() => ringsShown ?? real.rings();

  @override
  void addListener(VoidCallback listener) => real.addListener(listener);

  @override
  void removeListener(VoidCallback listener) => real.removeListener(listener);

  @override
  VolumeReport volume(
    Timeframe frame, {
    VolumeUnit unit = VolumeUnit.reps,
    Muscle? muscle,
    MusclePart? part,
    int? block,
  }) {
    reads++;
    final report = real.volume(frame, unit: unit, muscle: muscle, block: block);
    final chosen = less;
    if (chosen == null) return report;
    return VolumeReport(
      unit: report.unit,
      total: report.total,
      blocks: report.blocks,
      exercises: report.exercises,
      byMuscle: {
        for (final group in Muscle.values)
          group: VolumeAmount(
            value: 1,
            verdict: chosen.contains(group)
                ? UsualVerdict.less
                : UsualVerdict.usual,
          ),
      },
    );
  }

  @override
  BodyWeightReport bodyWeight(Timeframe frame) {
    if (noBodyWeight) return const BodyWeightReport(entries: []);
    final own = weights;
    return own == null
        ? real.bodyWeight(frame)
        : bodyWeightReport(own, today: sampleDay, frame: frame);
  }

  @override
  StrengthReport strength(Timeframe frame, {Muscle? muscle}) =>
      real.strength(frame, muscle: muscle);

  @override
  ExerciseReport exercise(String exerciseId, Timeframe frame) =>
      real.exercise(exerciseId, frame);

  @override
  LifetimeReport lifetime() => real.lifetime();

  @override
  WorkoutTimeReport workoutTime() => real.workoutTime();

  @override
  WorkoutSummary summary(PastWorkout workout) => real.summary(workout);

  @override
  List<WorkoutSuggestion> suggestions() => real.suggestions();

  @override
  ExerciseBest? bestOf(String exerciseId) => real.bestOf(exerciseId);
  @override
  AchievementReport achievements() => real.achievements();
  @override
  List<GoldMoment> goldMoments() => real.goldMoments();
  @override
  ({GoldMoment moment, int exercise, int set})? jumpOf(PastWorkout workout) =>
      real.jumpOf(workout);

  @override
  WorkoutProgress? workoutProgress(String planId) =>
      real.workoutProgress(planId);

  @override
  int get doneThisWeek => real.doneThisWeek;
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

Future<void> useLb(AppStores stores) =>
    stores.profile.save(const Profile(name: 'Alex', unit: WeightUnit.lb));

/// Shows [child] on its own in a scrolling column of the width of a phone.
Future<void> pumpCard(
  WidgetTester tester,
  Widget child, {
  double textScale = 1,
  double width = 390,
  bool calm = false,
}) => pumpZ(
  tester,
  SingleChildScrollView(
    child: Padding(padding: const EdgeInsets.all(12), child: child),
  ),
  size: Size(width, 900),
  textScale: textScale,
  calm: calm,
);

/// The page with [frame] chosen, tall enough for all of it.
Future<AppStores> pumpInsights(
  WidgetTester tester, {
  AppStores? stores,
  Timeframe frame = Timeframe.days7,
  Size size = const Size(390, 1300),
  double textScale = 1,
  bool calm = false,
}) async {
  final shown = stores ?? sampleStores();
  await pumpZ(
    tester,
    const InsightsPage(),
    stores: shown,
    size: size,
    textScale: textScale,
    calm: calm,
  );
  await tester.pumpAndSettle();
  if (frame != Timeframe.days7) {
    appState(tester).timeframe.value = frame;
    await tester.pumpAndSettle();
  }
  return shown;
}

AppState appState(WidgetTester tester) =>
    AppState.of(tester.element(find.byType(InsightsPage, skipOffstage: false)));

Future<void> tap(WidgetTester tester, Pattern label) async {
  await tester.tap(find.bySemanticsLabel(label).first);
  await tester.pumpAndSettle();
}

/// Starts [workout] again, logs one set and finishes it today.
Future<void> repeatToday(AppStores stores, PastWorkout workout) async {
  await stores.session.repeat(workout);
  final exercise = stores.session.current!.exercises.first;
  await stores.session.logSet(exercise.id, exercise.sets.first.planned);
  await stores.session.finish(const FinishDetails(minutes: 30));
}

/// A profile with one workout of today: one set of [exercise], or the first
/// one of this [kind].
Future<SampleStores> oneWorkout([
  ExerciseKind kind = ExerciseKind.strength,
]) async {
  final stores = sampleStores(SampleVariant.empty);
  await stores.session.startEmpty();
  await stores.session.addExercise(
    stores.exercises.all.firstWhere((e) => e.kind == kind),
  );
  final exercise = stores.session.current!.exercises.single;
  await stores.session.logSet(
    exercise.id,
    kind == ExerciseKind.cardio
        ? exercise.sets.first.planned
        : const SetEntry.strength(reps: 8, kg: 40),
  );
  await stores.session.finish(const FinishDetails(minutes: 30));
  return stores;
}
