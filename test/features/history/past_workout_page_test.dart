import 'package:zenith/ui/medals.dart';
import 'package:zenith/ui/progress_card.dart';
import 'package:zenith/features/progress/workout_progress_page.dart';
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/app/routes.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/domain/profile.dart';
import 'package:zenith/features/history/past_workout_page.dart';
import 'package:zenith/features/home/home_page.dart';
import 'package:zenith/features/insights/insights_page.dart';
import 'package:zenith/features/running/running_workout_page.dart';
import 'package:zenith/ui/icons.dart';

import '../../helpers/redesign_checks.dart';
import 'history_harness.dart';

const _start = Key('start');

/// The plus of the time sheet. The page behind has a "More" too.
Future<void> _oneMore(WidgetTester tester) async {
  await tester.tap(find.bySemanticsLabel('More').last);
  await tester.pumpAndSettle();
}

/// Opens the page of [id] from a page of its own, as Home does.
Future<void> _pump(
  WidgetTester tester,
  SampleStores stores,
  String id, {
  double textScale = 1,
  Size size = referenceSize,
  bool calm = false,
}) async {
  await pumpZ(
    tester,
    const SizedBox(key: _start),
    stores: stores,
    textScale: textScale,
    size: size,
    calm: calm,
  );
  unawaited(Routes.pastWorkout(tester.element(find.byKey(_start)), id));
  await tester.pumpAndSettle();
}

Future<void> _delete(WidgetTester tester) async {
  await tap(tester, 'More');
  await tap(tester, 'Delete workout');
}

void main() {
  testWidgets('shows the workout in kg and lb', (tester) async {
    final stores = sampleStores();
    await _pump(tester, stores, december(stores, 16).id);
    expect(find.text('Push day'), findsOneWidget);
    expect(find.text('kg lifted'), findsOneWidget);
    expect(find.byType(EquipmentIcon), findsWidgets);
    expect(find.text('Good'), findsOneWidget);

    await useLb(stores);
    await tester.pumpAndSettle();

    expect(find.text('lb lifted'), findsOneWidget);
  });

  testWidgets('corrects sets and mood from the page', (tester) async {
    final stores = sampleStores();
    final id = december(stores, 16).id;
    await _pump(tester, stores, id);

    await tap(tester, RegExp('^Correct Bench press'));
    await step(tester, 'More', 'Set 1, 8 reps');
    await tap(tester, 'Done');
    expect(find.text('Bench press changed'), findsOneWidget);
    // The note covers the bottom of the page for a while.
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
    // The mood lies below the progress and the exercises.
    await tester.drag(find.byType(ListView), const Offset(0, -300));
    await tester.pumpAndSettle();
    await tap(tester, 'Good');
    await tap(tester, 'Great');
    await tap(tester, 'Done');

    expect(stored(stores, id).exercises.first.sets.first.reps, 9);
    expect(stored(stores, id).mood, 5);
    expect(find.text('Great'), findsOneWidget);
  });

  testWidgets('corrects the time, only with Save', (tester) async {
    final stores = sampleStores();
    final id = december(stores, 16).id;
    await _pump(tester, stores, id);
    final change = RegExp(r'^Workout time, \d+ minutes, change$');

    await tap(tester, change);
    expect(find.text('Workout time'), findsOneWidget);
    await _oneMore(tester);
    await tester.tapAt(const Offset(20, 20));
    await tester.pumpAndSettle();
    expect(stored(stores, id).minutes, 52);

    await tap(tester, change);
    await _oneMore(tester);
    await tap(tester, 'Save');

    expect(stored(stores, id).minutes, 53);
    expect(find.text('53'), findsOneWidget);
  });

  testWidgets('opens at 300 for a longer workout', (tester) async {
    final stores = sampleStores();
    final id = december(stores, 16).id;
    await stores.history.saveMinutes(id, 1394);
    await _pump(tester, stores, id, textScale: 2, size: const Size(360, 780));
    const change = 'Workout time, 1394 minutes, change';
    expect(find.text('1394'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tap(tester, change);
    expect(find.text('300'), findsOneWidget);
    await tester.tapAt(const Offset(20, 20));
    await tester.pumpAndSettle();
    expect(stored(stores, id).minutes, 1394);

    await tap(tester, change);
    await tap(tester, 'Save');
    expect(stored(stores, id).minutes, 300);
    expect(find.text('300'), findsOneWidget);
  });

  testWidgets('says when the time cannot be written', (tester) async {
    final stores = sampleStores(SampleVariant.failing);
    final workout = stores.history.workouts.first;
    await _pump(tester, stores, workout.id);

    await tap(tester, RegExp('^Workout time'));
    await _oneMore(tester);
    await tap(tester, 'Save');

    expect(find.text("Couldn't save the workout"), findsOneWidget);
    expect(find.text('${workout.minutes}'), findsOneWidget);
  });

  testWidgets('keeps a change when the page is left right after it', (
    tester,
  ) async {
    final stores = sampleStores();
    final id = december(stores, 16).id;
    await _pump(tester, stores, id);
    await tap(tester, RegExp('^Correct Bench press'));

    await tester.tap(stepper('More', 'Set 1, 8 reps'));
    await tester.binding.handlePopRoute();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(find.byType(PastWorkoutPage), findsNothing);
    expect(stored(stores, id).exercises.first.sets.first.reps, 9);
  });

  testWidgets('deletes and can undo after the page has closed', (tester) async {
    final stores = sampleStores();
    final id = december(stores, 16).id;
    await _pump(tester, stores, id);

    await _delete(tester);

    expect(find.byType(PastWorkoutPage), findsNothing);
    expect(stores.history.workouts.where((w) => w.id == id), isEmpty);
    await tap(tester, 'Undo');
    expect(stored(stores, id).name, 'Push day');
  });

  testWidgets('can be deleted and restored from Home', (tester) async {
    final stores = sampleStores();
    final id = stores.history.workouts.first.id;
    await pumpZ(
      tester,
      const HomePage(),
      stores: stores,
      size: const Size(390, 1600),
    );
    await tester.pumpAndSettle();
    final row = find.bySemanticsLabel(RegExp('^Leg day, Yesterday'));
    await tester.ensureVisible(row.first);
    await tester.tap(row.first);
    await tester.pumpAndSettle();

    await _delete(tester);
    expect(row, findsNothing);
    await tap(tester, 'Undo');

    expect(stored(stores, id).name, 'Leg day');
    expect(row, findsWidgets);
  });

  testWidgets('can be deleted and restored from Insights', (tester) async {
    final stores = sampleStores();
    final id = stores.history.workouts.first.id;
    await pumpZ(
      tester,
      const InsightsPage(),
      stores: stores,
      size: const Size(390, 1300),
    );
    await tester.pumpAndSettle();
    await tap(tester, 'Leg day, Yesterday');

    await _delete(tester);
    expect(find.bySemanticsLabel('Leg day, Yesterday'), findsNothing);
    await tap(tester, 'Undo');

    expect(stored(stores, id).name, 'Leg day');
    expect(find.bySemanticsLabel('Leg day, Yesterday'), findsOneWidget);
  });

  testWidgets('repeats the workout', (tester) async {
    final stores = sampleStores();
    await _pump(tester, stores, december(stores, 16).id);

    await tap(tester, 'Repeat workout');

    expect(stores.session.current!.name, 'Push day');
    expect(find.byType(RunningWorkoutPage), findsOneWidget);
  });

  testWidgets('asks when another workout is running', (tester) async {
    final stores = sampleStores(SampleVariant.running);
    final running = stores.session.current;
    final leg = stores.history.workouts.first;
    await _pump(tester, stores, leg.id);

    await tap(tester, 'Repeat workout');

    expect(find.text('${running!.name} is still open'), findsOneWidget);
    expect(stores.session.current, running);
  });

  testWidgets('repeats a workout whose plan and exercise are deleted', (
    tester,
  ) async {
    final stores = sampleStores();
    final workout = december(stores, 16);
    await stores.plans.deletePlan(workout.planId!);
    await stores.exercises.delete(workout.exercises.first.exercise.id);
    await _pump(tester, stores, workout.id);
    expect(find.text('Bench press'), findsOneWidget);

    await tap(tester, 'Repeat workout');

    expect(
      stores.session.current!.exercises.first.exercise.name,
      'Bench press',
    );
  });

  testWidgets('says when nothing can be written', (tester) async {
    final stores = sampleStores(SampleVariant.failing);
    await stores.session.discard().catchError((_) {});
    final id = stores.history.workouts.first.id;
    await _pump(tester, stores, id);

    await _delete(tester);
    expect(find.text("Couldn't delete the workout"), findsOneWidget);
    expect(find.byType(PastWorkoutPage), findsOneWidget);
    await tester.pumpAndSettle(const Duration(seconds: 10));

    await tap(tester, RegExp('^Correct'));
    await tester.tap(find.bySemanticsLabel('Add set'));
    await tester.pumpAndSettle();
    expect(find.text("Couldn't save the workout"), findsOneWidget);
  });

  testWidgets('has accessible targets', (tester) async {
    final stores = sampleStores();
    await _pump(tester, stores, december(stores, 16).id);
    await expectAccessibleTargets(tester);
  });

  testWidgets('fits large text on a narrow screen', (tester) async {
    final stores = sampleStores();
    await _pump(
      tester,
      stores,
      december(stores, 16).id,
      textScale: 2,
      size: const Size(360, 780),
    );

    expect(tester.takeException(), isNull);
  });

  testWidgets('is still with reduced motion', (tester) async {
    final stores = sampleStores();
    await _pump(tester, stores, december(stores, 16).id, calm: true);

    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('leads to every time of its workout, on this one', (
    tester,
  ) async {
    final stores = sampleStores();
    final id = december(stores, 9).id;
    await _pump(tester, stores, id);

    expect(find.text('17 times since August'), findsOneWidget);
    await tap(tester, 'Progress, 17 times since August');

    expect(find.byType(WorkoutProgressPage), findsOneWidget);
    expect(find.textContaining('Wed 9 Dec'), findsOneWidget);
  });

  testWidgets('has no progress for a workout done once or without a plan', (
    tester,
  ) async {
    final stores = sampleStores();
    add(stores, id: 'once', at: DateTime(2026, 12, 20));
    await _pump(tester, stores, 'once');

    expect(find.byType(ZProgressCard), findsNothing);
  });

  testWidgets('a medal without an exercise opens in the sheet', (tester) async {
    final stores = sampleStores();
    await _pump(tester, stores, december(stores, 19).id);

    await tap(tester, 'Medal, 50 workouts');

    expect(find.byType(TurningMedal), findsOneWidget);
    expect(find.text('Done'), findsOneWidget);
  });

  testWidgets('corrects a level up to the highest of the gym', (tester) async {
    final stores = sampleStores();
    add(stores, id: 'run', at: sampleDay, exercises: [cardio()]);
    await stores.profile.save(const Profile(name: 'Alex', highestLevel: 5));
    await _pump(tester, stores, 'run');

    await tap(tester, RegExp('^Correct'));
    await step(tester, 'More', 'Set 1, level 5');

    expect(stored(stores, 'run').exercises.single.sets.single.level, 5);
  });
}
