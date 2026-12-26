import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/app/app_scope.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/domain/plan.dart';
import 'package:zenith/features/workouts/workouts_page.dart';

import '../scene.dart';

Future<void> _tap(WidgetTester tester, String label) async {
  await tester.tap(find.bySemanticsLabel(label).first);
  await tester.pumpAndSettle();
}

/// The pictures show the tab with its bars, so the app opens on it.
Future<void> _tab(WidgetTester tester) => _tap(tester, 'Workouts');

Future<void> _other(WidgetTester tester) async {
  await _tab(tester);
  await _tap(tester, 'Pull day, Sat 19 Dec');
}

Future<void> _add(WidgetTester tester) async {
  await _tab(tester);
  await _tap(tester, 'New workout or folder');
}

Future<void> _folder(WidgetTester tester) async {
  await _tab(tester);
  await _tap(tester, 'Travel, 2 workouts');
}

Future<void> _editFolder(WidgetTester tester) async {
  await _folder(tester);
  await _tap(tester, 'Edit folder Travel');
}

/// The bench press of Push day climbs from 8 to 12 reps, the longest short
/// text there is.
Future<void> _climbs(WidgetTester tester) async {
  await _tab(tester);
  final stores = AppScope.of(tester.element(find.byType(WorkoutsPage)));
  final plan = stores.plans.plans.firstWhere((plan) => plan.id == 'push-day');
  await stores.plans.savePlan(
    WorkoutPlan(
      id: plan.id,
      name: plan.name,
      style: plan.style,
      color: plan.color,
      folderId: plan.folderId,
      exercises: [
        plan.exercises.first.copyWith(way: WeightWay.climbs, topReps: 12),
        ...plan.exercises.skip(1),
      ],
    ),
  );
  await tester.pumpAndSettle();
}

Future<TestGesture> _lift(WidgetTester tester, String label) async {
  final finger = await tester.startGesture(
    tester.getCenter(find.bySemanticsLabel(label).first),
  );
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pumpAndSettle();
  return finger;
}

/// A workout over a closed folder.
Future<void> _carry(WidgetTester tester) async {
  await _tab(tester);
  await _tap(tester, 'Push day, Wed 16 Dec');
  final finger = await _lift(tester, 'Pull day, Sat 19 Dec');
  await finger.moveTo(
    tester.getCenter(find.bySemanticsLabel('Travel, 2 workouts').first),
  );
  await tester.pump(const Duration(milliseconds: 16));
  await tester.pump(const Duration(milliseconds: 400));
}

/// The folder has opened, and the workout goes between the two in it.
Future<void> _carryOpen(WidgetTester tester) async {
  await _carry(tester);
  await tester.pump(const Duration(milliseconds: 800));
  await tester.pump(const Duration(milliseconds: 500));
  await tester.pumpAndSettle();
}

/// Out of the folder, which holds the room at its end.
Future<void> _carryOut(WidgetTester tester) async {
  await _tab(tester);
  await _tap(tester, 'Travel, 2 workouts');
  final finger = await _lift(tester, 'Holiday, no gym');
  await finger.moveBy(const Offset(10, -170));
  await tester.pumpAndSettle();
}

Future<void> _carryFolder(WidgetTester tester) async {
  await _tab(tester);
  await _tap(tester, 'Push day, Wed 16 Dec');
  final finger = await _lift(tester, 'Short days, 3 workouts');
  await finger.moveBy(const Offset(20, -110));
  await tester.pumpAndSettle();
}

const workoutsScenes = <Scene>[
  Scene('workouts--climbs-320', act: _climbs, width: 320),
  Scene('workouts', act: _tab),
  Scene('workouts--add-menu', act: _add),
  Scene('workouts--other-card', act: _other),
  Scene('workouts-folder', act: _folder),
  Scene('workouts-folder--edit-folder', act: _editFolder),
  Scene('workouts--carry', act: _carry),
  Scene('workouts--carry-open', act: _carryOpen),
  Scene('workouts--carry-out', act: _carryOut),
  Scene('workouts--carry-folder', act: _carryFolder),
  Scene('running-workouts', variant: SampleVariant.running, act: _tab),
];
