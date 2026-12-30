import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/domain/cover.dart';
import 'package:zenith/domain/exercise.dart';
import 'package:zenith/domain/plan.dart';
import 'package:zenith/domain/profile.dart';
import 'package:zenith/domain/session.dart';
import 'package:zenith/features/running/running_workout_page.dart';
import 'package:zenith/theme/zenith_tokens.dart';

import '../../helpers/redesign_checks.dart';

/// A clock that moves only when a test says so.
class TestClock {
  DateTime time = DateTime(2026, 12, 22, 18);
  DateTime call() => time;
}

/// The page on sample stores, by default in the middle of a Push day: bench
/// press done, one set of overhead press. With [resting], 72 seconds of rest
/// are left, else the rest is skipped.
class Running {
  Running._(this.tester, this.clock, this.stores);
  final WidgetTester tester;
  final TestClock clock;
  final SampleStores stores;

  static Future<Running> pump(
    WidgetTester tester, {
    SampleVariant variant = SampleVariant.running,
    Size size = const Size(390, 1000),
    double textScale = 1,
    bool resting = false,
    bool calm = false,
    Duration later = Duration.zero,
    Future<void> Function(SampleStores stores)? prepare,
  }) async {
    final clock = TestClock();
    final stores = SampleStores(variant: variant, now: clock.call);
    // Time that passed since the data of the stores.
    clock.time = clock.time.add(later);
    await prepare?.call(stores);
    // The failing stores take no command, so their rest runs out instead.
    if (variant == SampleVariant.failing) {
      clock.time = clock.time.add(const Duration(seconds: 73));
    } else if (!resting) {
      stores.session.skipRest();
    }
    await pumpZ(
      tester,
      const RunningWorkoutPage(),
      stores: stores,
      size: size,
      textScale: textScale,
      calm: calm,
    );
    await tester.pumpAndSettle();
    return Running._(tester, clock, stores);
  }

  RunningWorkout get workout => stores.session.current!;

  SessionExercise named(String name) =>
      workout.exercises.firstWhere((e) => e.exercise.name == name);

  String get openName => workout.exercises
      .firstWhere((e) => e.id == workout.currentExerciseId)
      .exercise
      .name;

  List<SetEntry> logged(String name) => [
    for (final set in named(name).sets) ?set.logged,
  ];

  Future<void> tap(String label) async {
    final target = find.bySemanticsLabel(label).first;
    await tester.ensureVisible(target);
    await tester.pumpAndSettle();
    await tester.tap(target);
    await tester.pumpAndSettle();
    // The next tap is a deliberate one, not the second of a double tap.
    await tester.pump(ZMotion.tapGuard);
  }

  Future<void> pass(Duration time) async {
    clock.time = clock.time.add(time);
    await tester.pump(time);
    await tester.pump();
  }

  /// A finger up (negative) or down on the card, slow enough to be no flick.
  Future<void> roll(double way) async {
    await tester.timedDragFrom(
      tester.getTopLeft(find.bySemanticsLabel('Current exercise')) +
          const Offset(60, 40),
      Offset(0, way),
      const Duration(milliseconds: 600),
    );
    await tester.pumpAndSettle();
  }

  /// Lets a note go away, whose timer would else outlive the test.
  Future<void> expireNotes() async {
    await tester.pump(const Duration(seconds: 6));
  }
}

Future<void> useLb(SampleStores stores) =>
    stores.profile.save(const Profile(name: 'Alex', unit: WeightUnit.lb));

/// An exercise of the catalogue.
ExerciseInfo catalogue(SampleStores stores, String name) =>
    stores.exercises.all.firstWhere((e) => e.name == name);

/// Adds pull-ups with 12.5 kg to the running workout.
Future<void> addWeightedPullUps(SampleStores stores) async {
  await stores.session.addExercise(catalogue(stores, 'Pull-up'));
  final added = stores.session.current!.exercises.last;
  await stores.session.logSet(
    added.id,
    const SetEntry.strength(reps: 8, kg: 12.5),
  );
}

/// A workout with one set of [exercise].
WorkoutPlan cardioPlan(
  ExerciseInfo exercise, {
  int seconds = 600,
  int level = 0,
}) => WorkoutPlan(
  id: 'row',
  name: 'Row',
  style: CoverStyle.rings,
  color: CoverColor.peach,
  exercises: [
    PlannedExercise(
      id: 'row-1',
      exercise: exercise,
      restSeconds: 0,
      sets: [SetEntry.cardio(seconds: seconds, level: level)],
    ),
  ],
);

/// Starts a workout with an own exercise that is logged without a level.
Future<void> startWalk(SampleStores stores) async {
  final walk = await stores.exercises.create(
    const OwnExerciseDraft(
      name: 'Walk',
      kind: ExerciseKind.cardio,
      logsLevel: false,
    ),
  );
  // Planned before the level was switched off.
  await stores.session.start(cardioPlan(walk, level: 5));
}
