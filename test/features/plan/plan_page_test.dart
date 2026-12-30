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
import 'package:zenith/features/plan/set_list.dart';
import 'package:zenith/ui/controls.dart';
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
  Future<Undo> movePlan(String id, {String? folderId, String? before}) =>
      inner.movePlan(id, folderId: folderId, before: before);
  @override
  Future<Undo> moveFolder(String id, {String? before}) =>
      inner.moveFolder(id, before: before);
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
  Undo? restorerOf(String id) => inner.restorerOf(id);
  @override
  Future<TakenOver?> storeUnsaved() => inner.storeUnsaved();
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

  testWidgets('a new workout is stored in its folder', (tester) async {
    final stores = sampleStores();
    final folder = stores.plans.folders.first.id;
    await pumpPlan(
      tester,
      page: PlanPage(folderId: folder),
      stores: stores,
    );

    await tester.enterText(find.byType(TextField), 'Hotel');
    await stored(tester);
    await _leave(tester);

    expect(find.text('Hotel added'), findsOneWidget);
    final saved = stores.plans.plans.firstWhere((p) => p.name == 'Hotel');
    expect(saved.folderId, folder);
    await tap(tester, 'Undo');
    expect(stores.plans.plans.any((p) => p.name == 'Hotel'), isFalse);
    await endNotes(tester);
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

    final saved = stores.plans.plans.single;
    expect(saved.name, 'Workout');
    expect(saved.exercises.single.exercise.name, 'Bench press');
    expect(find.text('Start workout'), findsOneWidget);
    expect(find.text('Save workout'), findsOneWidget);
  });

  testWidgets('a new workout is saved with its button', (tester) async {
    final stores = await pumpPlan(
      tester,
      page: const PlanPage(),
      stores: sampleStores(SampleVariant.empty),
    );
    ZButton save() =>
        tester.widget(find.widgetWithText(ZButton, 'Save workout'));
    expect(save().onPressed, isNull);

    await tester.enterText(find.byType(TextField), 'Push day');
    await tester.pump();
    expect(save().onPressed, isNotNull);
    // Saved at once, before the pause of typing is over.
    await tap(tester, 'Save workout');

    expect(find.byType(PlanPage), findsNothing);
    expect(stores.plans.plans.single.name, 'Push day');
    expect(find.text('Push day saved'), findsOneWidget);
    expect(find.text('Push day added'), findsNothing);
    await tap(tester, 'Undo');
    expect(stores.plans.plans, isEmpty);
    await endNotes(tester);
  });

  testWidgets('a new workout that was started says nothing', (tester) async {
    await pumpPlan(tester, page: const PlanPage());
    await tap(tester, 'Add exercises');
    await tap(tester, 'Add Bench press');
    await tap(tester, 'Add 1 exercise');
    final start = tester.widget<ZButton>(
      find.widgetWithText(ZButton, 'Start workout'),
    );
    expect(start.kind, ZButtonKind.second);

    await tap(tester, 'Start workout');

    expect(find.byType(RunningWorkoutPage), findsOneWidget);
    expect(find.textContaining('saved'), findsNothing);
    expect(find.textContaining('added'), findsNothing);
  });

  testWidgets('a workout that exists has no button to save', (tester) async {
    await pumpPlan(tester);

    expect(find.text('Save workout'), findsNothing);
    final start = tester.widget<ZButton>(
      find.widgetWithText(ZButton, 'Start workout'),
    );
    expect(start.kind, ZButtonKind.main);
  });

  testWidgets('saving stays in reach with large text and a keyboard', (
    tester,
  ) async {
    await pumpPlan(
      tester,
      page: const PlanPage(),
      stores: sampleStores(SampleVariant.empty),
      size: const Size(360, 800),
      textScale: 2,
      calm: true,
    );
    tester.view.viewInsets = const FakeViewPadding(bottom: 336);
    addTearDown(tester.view.resetViewInsets);
    await tester.enterText(find.byType(TextField), 'Push day');
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Save workout').hitTestable(), findsOneWidget);
    await expectAccessibleTargets(tester);
    await stored(tester);
  });

  testWidgets('swaps through the picker and takes it back', (tester) async {
    final stores = await pumpPlan(tester);
    await openBench(tester);

    await tap(tester, 'Swap');
    expect(find.byType(ExercisePickerPage), findsOneWidget);
    await tester.tap(find.text('Front squat'));
    await tester.pumpAndSettle();

    expect(pushDayOf(stores).exercises.first.exercise.name, 'Front squat');
    expect(find.text('Swapped for Front squat'), findsOneWidget);
    // The page, with the note free, not a sheet.
    expect(find.text('Swap'), findsNothing);
    await tap(tester, 'Undo');
    expect(pushDayOf(stores).exercises.first.exercise.name, 'Bench press');
    await endNotes(tester);
  });

  testWidgets('back from the picker returns to the same sheet', (tester) async {
    final stores = await pumpPlan(tester);
    await openBench(tester);
    await tap(tester, 'Each set');

    // Below the sets and the weight, so scrolled to.
    await tester.ensureVisible(find.text('Swap'));
    await tester.pumpAndSettle();
    await tap(tester, 'Swap');
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(find.byType(ExercisePickerPage), findsNothing);
    expect(find.text('Swap'), findsOneWidget);
    // Still on "Each set".
    expect(find.byType(SetList), findsOneWidget);
    expect(pushDayOf(stores).exercises.first.exercise.name, 'Bench press');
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

  testWidgets('a failed write shows a note and keeps the change', (
    tester,
  ) async {
    await pumpPlan(tester, stores: sampleStores(SampleVariant.failing));
    await tester.enterText(find.byType(TextField), 'Heavy push');
    await stored(tester);
    expect(find.text("Couldn't save the workout"), findsOneWidget);
    expect(find.text('Heavy push'), findsOneWidget);
    await endNotes(tester);

    await tap(tester, 'Start workout');
    expect(find.byType(RunningWorkoutPage), findsNothing);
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

    // Leaving tries a few more times and then says so.
    await _leave(tester);
    await tester.pump(const Duration(seconds: 3));
    expect(find.byType(PlanPage), findsNothing);
    expect(find.text("Couldn't save the workout"), findsOneWidget);
    await endNotes(tester);
  });

  testWidgets('a change is stored and can be taken back after leaving', (
    tester,
  ) async {
    final stores = await pumpPlan(tester);
    await tester.enterText(find.byType(TextField), 'Heavy push');
    await stored(tester);
    expect(pushDayOf(stores).name, 'Heavy push');
    expect(find.textContaining('Save'), findsNothing);

    await _leave(tester);

    expect(find.byType(PlanPage), findsNothing);
    expect(find.text('Heavy push changed'), findsOneWidget);
    await expectAccessibleTargets(tester);
    await tap(tester, 'Undo');
    expect(pushDayOf(stores).name, 'Push day');
    await endNotes(tester);
  });

  testWidgets('leaving at once stores what was just typed', (tester) async {
    final stores = await pumpPlan(tester);
    await tester.enterText(find.byType(TextField), 'Heavy push');
    await tester.pump();

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(pushDayOf(stores).name, 'Heavy push');
    await endNotes(tester);
  });

  testWidgets('leaving without changes says nothing', (tester) async {
    await pumpPlan(tester);

    await _leave(tester);

    expect(find.text('Push day changed'), findsNothing);
    expect(find.text('Undo'), findsNothing);
  });

  testWidgets('the background stores what waits', (tester) async {
    final stores = await pumpPlan(tester);
    await tester.enterText(find.byType(TextField), 'Heavy push');
    await tester.pump();

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await tester.pump();

    expect(pushDayOf(stores).name, 'Heavy push');
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
  });

  testWidgets('the back swipe of iOS just leaves', (tester) async {
    await pumpPlan(tester);
    await tester.enterText(find.byType(TextField), 'Heavy push');
    await stored(tester);

    await tester.dragFrom(const Offset(5, 400), const Offset(300, 0));
    await tester.pumpAndSettle();

    expect(find.byType(PlanPage), findsNothing);
    expect(find.text('Heavy push changed'), findsOneWidget);
    await endNotes(tester);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('a started workout takes what was just typed, without a note', (
    tester,
  ) async {
    final stores = await pumpPlan(tester);
    await tester.enterText(find.byType(TextField), 'Heavy push');
    await tester.pump();

    await tap(tester, 'Start workout');

    expect(pushDayOf(stores).name, 'Heavy push');
    expect(stores.session.current!.name, 'Heavy push');
    expect(find.text('Heavy push changed'), findsNothing);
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

  testWidgets('a row and its sheet follow the way of the exercise', (
    tester,
  ) async {
    await pumpPlan(tester, fixed: false);

    await tap(tester, 'Bench press, 4 × 8, 60 kg');
    await tap(tester, 'Climbs');
    await closeSheet(tester);

    expect(find.text('4 × 8 to 12, 60 kg'), findsOneWidget);
  });
}
