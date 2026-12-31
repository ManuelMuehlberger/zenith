import 'package:flutter/foundation.dart';

import '../domain/cover.dart';
import '../domain/insights.dart';
import '../domain/plan.dart';
import '../domain/plan_trace.dart';
import '../domain/stores.dart';
import 'sample_auto_backup.dart';
import 'sample_data.dart';
import 'sample_insights.dart';
import 'sample_library_stores.dart';
import 'sample_phone_store.dart';
import 'sample_session_store.dart';

// policy: allow-public-api users of the stores need their exception.
export 'sample_data.dart' show SampleFailure;

/// What the sample app can show.
// policy: allow-public-api the debug page of the sample app switches it.
enum SampleVariant {
  /// The whole sample history.
  full,

  /// A Push day with 5 of 13 sets done and 1:12 of rest left.
  running,

  /// A new profile without any workout.
  empty,

  /// Workouts to start, no history.
  firstDay,

  /// The workouts of the last 7 days only.
  firstWeek,

  /// Like [running], and every command throws [SampleFailure].
  failing,
}

/// Every store in memory, filled with sample data. Today is 22 December 2026.
/// The commands change the data, so screens can be clicked through.
// policy: allow-public-api the sample app, gallery and tests start from it.
class SampleStores extends AppStores {
  /// [now] replaces the clock, which else starts at 18:00 and runs.
  factory SampleStores({
    SampleVariant variant = SampleVariant.full,
    Clock? now,
  }) {
    final data = SampleData(
      now: now ?? _runningClock(),
      fails: variant == SampleVariant.failing,
    );
    _fill(data, variant);
    // The sample phone has 7 days chosen, as most pictures are drawn.
    final phone = SamplePhoneStore(data.now)..timeframe = Timeframe.days7;
    final backup = SampleBackupStore(data, phone);
    return SampleStores._(
      data,
      variant,
      phone,
      backup,
      SampleAutoBackup(data.now, openBackup: backup.open),
    );
  }

  SampleStores._(
    this.data,
    this.variant,
    SamplePhoneStore phone,
    SampleBackupStore backup,
    this.sampleAutoBackup,
  ) : super(
        profile: SampleProfileStore(data),
        exercises: SampleExerciseStore(data),
        plans: SamplePlanStore(data),
        session: SampleSessionStore(data),
        history: SampleHistoryStore(data),
        insights: SampleInsightsReader(data),
        backup: backup,
        autoBackup: sampleAutoBackup,
        now: data.now,
        phone: phone,
        liveTarget: ValueNotifier(null),
      );

  final SampleVariant variant;

  /// What the automatic backup shows is set here.
  final SampleAutoBackup sampleAutoBackup;

  /// What all these stores hold.
  final SampleData data;
}

Clock _runningClock() {
  final start = DateTime(2026, 12, 22, 18);
  final watch = Stopwatch()..start();
  return () => start.add(watch.elapsed);
}

void _fill(SampleData data, SampleVariant variant) {
  data.loadExercises();
  switch (variant) {
    case SampleVariant.empty:
      return;
    case SampleVariant.firstDay:
      data.loadPlans(all: false);
      data.putBodyWeight(78.4);
    case SampleVariant.firstWeek:
      data.loadPlans(all: false);
      data.loadHistory(since: DateTime(2026, 12, 16));
    case SampleVariant.full:
      data.loadPlans();
      data.loadHistory();
    case SampleVariant.running || SampleVariant.failing:
      data.loadPlans();
      data.loadHistory();
      useEarlierPushDay(data);
      startSamplePushDay(data);
  }
}

/// The pictures of the running workout and of finish compare with other sets
/// than the history has for 16 December.
// policy: allow-public-api used while the variants are filled.
void useEarlierPushDay(SampleData data) {
  const earlier = {
    'bench-press': (60.0, [8, 8, 7, 7]),
    'overhead-press': (40.0, [8, 7, 6]),
    'incline-dumbbell': (22.0, [10, 9, 9]),
    'lateral-raise': (10.0, [12, 12, 10]),
  };
  final index = data.history.indexWhere(
    (w) => w.startedAt.month == 12 && w.startedAt.day == 16,
  );
  final workout = data.history[index];
  data.history[index] = copyPastWorkout(
    workout,
    exercises: [
      for (final exercise in workout.exercises)
        copyPastExercise(exercise, [
          for (final reps in earlier[exercise.exercise.id]!.$2)
            SetEntry.strength(
              reps: reps,
              kg: earlier[exercise.exercise.id]!.$1,
            ),
        ]),
    ],
  );
}

/// Push day after 18:44, with bench press done and one set of overhead press.
// policy: allow-public-api used while the variants are filled.
void startSamplePushDay(SampleData data) {
  final now = data.now();
  final plan = data.plans.firstWhere((plan) => plan.id == 'push-day');
  // 72 of the 120 seconds of rest are left.
  final loggedAt = now.subtract(const Duration(seconds: 48));
  data.running = sessionFromPlan(
    data,
    plan,
    startedAt: now.subtract(const Duration(minutes: 18, seconds: 44)),
    style: CoverStyle.mosaic,
    logged: const [
      [(8, 62.5), (8, 62.5), (8, 62.5), (7, 62.5)],
      [(8, 40)],
    ],
    lastLoggedAt: loggedAt,
  );
  data.trace = PlanTrace.of(plan, data.running!.exercises);
  data.rest = restFrom(loggedAt, plan.exercises[1].restSeconds);
  data.restSetId = data.running!.exercises[1].sets.first.id;
}
