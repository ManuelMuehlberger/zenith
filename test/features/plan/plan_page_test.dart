import 'package:zenith/ui/progress_card.dart';
import 'package:zenith/features/progress/workout_progress_page.dart';
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/domain/exercise.dart';
import 'package:zenith/domain/plan.dart';
import 'package:zenith/domain/stores.dart';
import 'package:zenith/features/exercises/exercise_picker_page.dart';
import 'package:zenith/features/plan/plan_page.dart';
import 'package:zenith/features/running/running_workout_page.dart';

import '../../helpers/redesign_checks.dart';
import 'plan_harness.dart';

const _menu = 'Cover, folder and more';

/// Deletes, but cannot take it back.
class _NoWayBack implements PlanStore {
  @override
  String? get coverFolder => null;

  @override
  Future<String> keepCoverPicture(String path) => throw UnimplementedError();

  _NoWayBack(this.inner);
  final PlanStore inner;

  @override
  List<WorkoutPlan> get plans => inner.plans;
  @override
  List<PlanFolder> get folders => inner.folders;
  @override
  WorkoutPlan draftPlan({String? folderId}) =>
      inner.draftPlan(folderId: folderId);
  @override
  PlannedExercise plannedFor(ExerciseInfo exercise) =>
      inner.plannedFor(exercise);
  @override
  Future<void> savePlan(WorkoutPlan plan) => inner.savePlan(plan);
  @override
  Future<WorkoutPlan> duplicatePlan(String id) => inner.duplicatePlan(id);
  @override
  Future<Undo> deletePlan(String id) async {
    await inner.deletePlan(id);
    return () async => throw const SampleFailure();
  }

  @override
  Future<void> addStarter(StarterPlan starter) => inner.addStarter(starter);
  @override
  Future<PlanFolder> createFolder(String name) => inner.createFolder(name);
  @override
  Future<void> renameFolder(String id, String name) =>
      inner.renameFolder(id, name);
  @override
  Future<Undo> removeFolder(String id) => inner.removeFolder(id);
  @override
  WorkoutPlan? get unsaved => inner.unsaved;
  @override
  Future<void> keepUnsaved(WorkoutPlan plan) => inner.keepUnsaved(plan);
  @override
  Future<void> dropUnsaved() => inner.dropUnsaved();
  @override
  void addListener(VoidCallback listener) => inner.addListener(listener);
  @override
  void removeListener(VoidCallback listener) => inner.removeListener(listener);
}

Future<void> _leave(WidgetTester tester) => tap(tester, 'Back');

void main() {
  testWidgets('leaving a new workout empty stores nothing', (tester) async {
    final stores = await pumpPlan(
      tester,
      page: const PlanPage(),
      stores: sampleStores(SampleVariant.empty),
    );

    await _leave(tester);

    expect(stores.plans.plans, isEmpty);
  });

  testWidgets('a new workout is saved into its folder', (tester) async {
    final stores = sampleStores();
    final folder = stores.plans.folders.first.id;
    await pumpPlan(
      tester,
      page: PlanPage(folderId: folder),
      stores: stores,
    );

    await tester.enterText(find.byType(TextField), 'Hotel');
    await tester.pumpAndSettle();
    await tap(tester, 'Save workout');

    final saved = stores.plans.plans.firstWhere((p) => p.name == 'Hotel');
    expect(saved.folderId, folder);
  });

  testWidgets('a new workout gets exercises from the picker', (tester) async {
    final stores = await pumpPlan(
      tester,
      page: const PlanPage(),
      stores: sampleStores(SampleVariant.empty),
    );

    await tap(tester, 'Add exercises');
    expect(find.byType(ExercisePickerPage), findsOneWidget);
    await tap(tester, 'Add Bench press');
    await tap(tester, 'Add 1 exercise');
    expect(stores.plans.plans, isEmpty);
    await tap(tester, 'Save workout');

    expect(find.text('Save workout'), findsNothing);
    final saved = stores.plans.plans.single;
    expect(saved.name, 'Workout');
    expect(saved.exercises.single.exercise.name, 'Bench press');
    expect(find.text('Start workout'), findsOneWidget);
  });

  testWidgets('swaps through the picker and takes it back', (tester) async {
    final stores = await pumpPlan(tester);
    await openBench(tester);

    await tap(tester, 'Swap');
    expect(find.byType(ExercisePickerPage), findsOneWidget);
    await tester.tap(find.text('Front squat'));
    await tester.pumpAndSettle();

    expect(onPage(stores).exercises.first.exercise.name, 'Front squat');
    expect(find.text('Swapped for Front squat'), findsOneWidget);
    await tap(tester, 'Undo');
    expect(onPage(stores).exercises.first.exercise.name, 'Bench press');
    await endNotes(tester);
  });

  testWidgets('starts the workout', (tester) async {
    final stores = await pumpPlan(tester);

    await tap(tester, 'Start workout');

    expect(find.byType(RunningWorkoutPage), findsOneWidget);
    expect(stores.session.current!.planId, 'push-day');
  });

  testWidgets('duplicates to the copy', (tester) async {
    final stores = await pumpPlan(tester);
    final count = stores.plans.plans.length;
    await tap(tester, _menu);

    await tester.tap(find.text('Duplicate'));
    await tester.pumpAndSettle();

    expect(find.text('Workout duplicated'), findsOneWidget);
    expect(find.text('Push day copy'), findsOneWidget);
    await tap(tester, 'Undo');
    expect(find.text('Push day'), findsOneWidget);
    expect(stores.plans.plans, hasLength(count));
    await endNotes(tester);
  });

  testWidgets('deletes, leaves and offers undo', (tester) async {
    final stores = await pumpPlan(tester);
    await tap(tester, _menu);

    await tester.tap(find.text('Delete workout'));
    await tester.pumpAndSettle();

    expect(find.byType(PlanPage), findsNothing);
    expect(find.text('Push day deleted'), findsOneWidget);
    await tap(tester, 'Undo');
    expect(pushDayOf(stores).name, 'Push day');
    await endNotes(tester);
  });

  testWidgets('an undo that fails says so after the page is gone', (
    tester,
  ) async {
    final sample = sampleStores();
    final stores = AppStores(
      profile: sample.profile,
      exercises: sample.exercises,
      plans: _NoWayBack(sample.plans),
      session: sample.session,
      history: sample.history,
      insights: sample.insights,
      backup: sample.backup,
      now: sample.now,
    );
    await pumpZ(tester, const SizedBox(key: Key('start')), stores: stores);
    unawaited(
      Navigator.of(
        tester.element(find.byKey(const Key('start'))),
      ).push<void>(MaterialPageRoute(builder: (_) => pushDay)),
    );
    await tester.pumpAndSettle();
    await tap(tester, _menu);
    await tester.tap(find.text('Delete workout'));
    await tester.pumpAndSettle();

    await tap(tester, 'Undo');

    expect(find.text("Couldn't undo"), findsOneWidget);
    await endNotes(tester);
  });

  testWidgets('a failed save shows a note and keeps the page', (tester) async {
    await pumpPlan(tester, stores: sampleStores(SampleVariant.failing));
    await tester.enterText(find.byType(TextField), 'Heavy push');
    await tester.pumpAndSettle();

    await tap(tester, 'Save changes');
    expect(find.text("Couldn't save the workout"), findsOneWidget);
    expect(find.text('Heavy push'), findsOneWidget);
    await endNotes(tester);

    await tap(tester, 'Start workout');
    expect(find.byType(RunningWorkoutPage), findsNothing);
    await _leave(tester);
    await tap(tester, 'Save');
    expect(find.byType(PlanPage), findsOneWidget);
    expect(find.text('Save changes'), findsOneWidget);
    await endNotes(tester);

    await tap(tester, _menu);
    await tester.tap(find.text('Delete workout'));
    await tester.pumpAndSettle();
    expect(find.text("Couldn't delete the workout"), findsOneWidget);
    expect(find.byType(PlanPage), findsOneWidget);
    await tap(tester, _menu);
    await tester.tap(find.text('Duplicate'));
    await tester.pumpAndSettle();
    expect(find.text("Couldn't duplicate the workout"), findsOneWidget);
    await endNotes(tester);
  });

  testWidgets('saving stays on the page', (tester) async {
    final stores = await pumpPlan(tester);
    expect(find.text('Save changes'), findsNothing);
    await tester.enterText(find.byType(TextField), 'Heavy push');
    await tester.pumpAndSettle();

    await tap(tester, 'Save changes');

    expect(find.byType(PlanPage), findsOneWidget);
    expect(find.text('Save changes'), findsNothing);
    expect(pushDayOf(stores).name, 'Heavy push');
    await _leave(tester);
    expect(find.byType(PlanPage), findsNothing);
  });

  testWidgets('starting saves the changes first', (tester) async {
    final stores = await pumpPlan(tester);
    await tester.enterText(find.byType(TextField), 'Heavy push');
    await tester.pumpAndSettle();

    await tap(tester, 'Start workout');

    expect(pushDayOf(stores).name, 'Heavy push');
    expect(stores.plans.unsaved, isNull);
    expect(stores.session.current!.name, 'Heavy push');
  });

  Future<SampleStores> changedPage(WidgetTester tester) async {
    final stores = await pumpPlan(tester);
    await tester.enterText(find.byType(TextField), 'Heavy push');
    await tester.pumpAndSettle();
    await _leave(tester);
    expect(find.text('Save your changes?'), findsOneWidget);
    expect(find.text('Heavy push was changed.'), findsOneWidget);
    return stores;
  }

  testWidgets('leaving with changes can save them', (tester) async {
    final stores = await changedPage(tester);

    await tap(tester, 'Save');

    expect(find.byType(PlanPage), findsNothing);
    expect(pushDayOf(stores).name, 'Heavy push');
    expect(stores.plans.unsaved, isNull);
  });

  testWidgets('leaving with changes can discard them', (tester) async {
    final stores = await changedPage(tester);

    await tap(tester, 'Discard changes');

    expect(find.byType(PlanPage), findsNothing);
    expect(pushDayOf(stores).name, 'Push day');
    expect(stores.plans.unsaved, isNull);
  });

  testWidgets('leaving with changes can be taken back', (tester) async {
    final stores = await changedPage(tester);
    await expectAccessibleTargets(tester);

    await tap(tester, 'Keep editing');

    expect(find.byType(PlanPage), findsOneWidget);
    expect(find.text('Heavy push'), findsOneWidget);
    expect(stores.plans.unsaved!.name, 'Heavy push');
    // Also by the back gesture of the system, and by closing the question.
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Save your changes?'), findsOneWidget);
    await closeSheet(tester);
    expect(find.byType(PlanPage), findsOneWidget);
    expect(stores.plans.unsaved!.name, 'Heavy push');
  });

  testWidgets('the back swipe of iOS asks as well', (tester) async {
    await pumpPlan(tester);
    await tester.enterText(find.byType(TextField), 'Heavy push');
    await tester.pumpAndSettle();

    await tester.dragFrom(const Offset(5, 400), const Offset(30, 0));
    await tester.pumpAndSettle();
    expect(find.text('Save your changes?'), findsNothing);
    await tester.dragFrom(const Offset(5, 400), const Offset(200, 0));
    await tester.pumpAndSettle();

    expect(find.text('Save your changes?'), findsOneWidget);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('unsaved changes of another workout are settled first', (
    tester,
  ) async {
    final stores = sampleStores();
    final other = stores.plans.plans.firstWhere((p) => p.id != 'push-day');
    await stores.plans.keepUnsaved(
      WorkoutPlan(
        id: other.id,
        name: 'Changed',
        style: other.style,
        color: other.color,
        exercises: other.exercises,
      ),
    );

    await pumpPlan(tester, stores: stores);
    expect(find.text('Changed has unsaved changes'), findsOneWidget);
    // Closing the question goes on with them, so that nothing is lost.
    await closeSheet(tester);

    expect(find.text('Changed'), findsOneWidget);
    expect(stores.plans.unsaved!.name, 'Changed');
  });

  testWidgets('leads to every time of the workout, on the latest', (
    tester,
  ) async {
    await pumpPlan(tester);

    await tap(tester, 'Progress, 17 times since August');

    expect(find.byType(WorkoutProgressPage), findsOneWidget);
    expect(find.textContaining('Wed 16 Dec'), findsOneWidget);
  });

  testWidgets('a workout never done has no progress', (tester) async {
    await pumpPlan(tester, stores: sampleStores(SampleVariant.firstDay));

    expect(find.byType(ZProgressCard), findsNothing);
  });
}
