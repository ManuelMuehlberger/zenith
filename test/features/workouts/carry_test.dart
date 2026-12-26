import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/features/workouts/carriable.dart';
import 'package:zenith/features/workouts/folder_stack.dart';
import 'package:zenith/features/workouts/page_cards.dart';
import 'package:zenith/features/workouts/workout_card.dart';

import 'workouts_harness.dart';

const _push = 'Push day, Wed 16 Dec';
const _pull = 'Pull day, Sat 19 Dec';
const _legs = 'Leg day, Yesterday';
const _start = {
  '': ['Push day', 'Pull day', 'Leg day'],
  'Travel': ['Holiday, no gym', 'Hotel gym'],
  'Short days': ['Short full body', 'Arms and core', 'Quick push'],
};

const _tall = Size(390, 1100);

Offset _centre(WidgetTester tester, String label) =>
    tester.getCenter(control(label).first);

void main() {
  testWidgets('let go where it was, nothing changes', (tester) async {
    final stores = await pumpWorkouts(tester);
    for (final label in [_push, _pull, _legs]) {
      final before = tester.getTopLeft(find.byType(FolderStack).first);
      final finger = await lift(tester, label);
      expect(find.byType(CarriedCard), findsOneWidget);
      await letGo(tester, finger);
      expect(find.byType(CarriedCard), findsNothing);
      expect(placesOf(stores), _start);
      expect(tester.getTopLeft(find.byType(FolderStack).first), before);
    }
    expect(find.text('Undo'), findsNothing);
  });

  testWidgets('a workout goes into a closed folder and back with Undo', (
    tester,
  ) async {
    final stores = await pumpWorkouts(tester, size: _tall);
    final finger = await lift(tester, _legs);
    await carryTo(tester, finger, _centre(tester, 'Travel, 2 workouts'));
    await letGo(tester, finger);

    expect(placesOf(stores), {
      ..._start,
      '': ['Push day', 'Pull day'],
      'Travel': ['Holiday, no gym', 'Hotel gym', 'Leg day'],
    });
    expect(find.text('Leg day moved to Travel'), findsOneWidget);
    // It stays closed, and the open card open.
    expect(control('Travel, 3 workouts'), findsOneWidget);
    expect(control('Start workout'), findsOneWidget);

    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(placesOf(stores), _start);
    await endNotes(tester);
  });

  testWidgets('a workout changes its place outside of folders', (tester) async {
    final stores = await pumpWorkouts(tester, size: _tall);
    await tap(tester, _push);
    final finger = await lift(tester, _legs);
    await carryTo(tester, finger, _centre(tester, _push));
    await letGo(tester, finger);

    expect(placesOf(stores)[''], ['Leg day', 'Push day', 'Pull day']);
    expect(find.text('Leg day moved'), findsOneWidget);
    // The new first one does not open by itself.
    expect(control('Start workout'), findsNothing);
    await endNotes(tester);
  });

  testWidgets('a folder opens below the finger, to choose the place', (
    tester,
  ) async {
    final stores = await pumpWorkouts(tester, size: _tall);
    await tap(tester, _push);
    final finger = await lift(tester, _pull);
    final travel = _centre(tester, 'Travel, 2 workouts');
    await carryTo(tester, finger, travel);
    await tester.pump(const Duration(milliseconds: 800));
    await tester.pumpAndSettle();
    expect(control('Hotel gym'), findsOneWidget);
    // The room opens below the finger, which has not moved.
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();
    final first = tester.getTopLeft(find.byType(FolderStack).first).dy;
    expect(tester.getTopLeft(find.byType(WorkoutCard).at(3)).dy, first + 76);

    await carryTo(tester, finger, travel + const Offset(0, 76), from: travel);
    await letGo(tester, finger);
    expect(placesOf(stores)['Travel'], [
      'Holiday, no gym',
      'Pull day',
      'Hotel gym',
    ]);
    // It stays open and shows the workout.
    expect(control('Close Travel'), findsOneWidget);
    expect(control(_pull), findsOneWidget);
    await endNotes(tester);
  });

  testWidgets('a workout goes out of its folder', (tester) async {
    final stores = await pumpWorkouts(tester, size: _tall);
    await tap(tester, 'Travel, 2 workouts');
    final finger = await lift(tester, 'Holiday, no gym');
    // It is still at its place.
    expect(find.text('1 workout'), findsOneWidget);
    await carryTo(tester, finger, _centre(tester, _pull));
    await letGo(tester, finger);

    expect(placesOf(stores), {
      ..._start,
      '': ['Push day', 'Holiday, no gym', 'Pull day', 'Leg day'],
      'Travel': ['Hotel gym'],
    });
    expect(find.text('Holiday, no gym moved out of Travel'), findsOneWidget);
    expect(control('Close Travel'), findsOneWidget);
    await endNotes(tester);
  });

  testWidgets('a folder goes before another one, never into it', (
    tester,
  ) async {
    final stores = await pumpWorkouts(tester, size: _tall);
    await tap(tester, _push);
    final finger = await lift(tester, 'Short days, 3 workouts');
    expect(find.byType(NewFolderSpot), findsNothing);
    final travel = _centre(tester, 'Travel, 2 workouts');
    await carryTo(tester, finger, travel);
    await tester.pump(const Duration(seconds: 1));
    await letGo(tester, finger);

    expect(stores.plans.folders.map((f) => f.name), ['Short days', 'Travel']);
    expect(placesOf(stores)['Travel'], _start['Travel']);
    expect(find.text('Short days moved'), findsOneWidget);
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(stores.plans.folders.map((f) => f.name), ['Travel', 'Short days']);
    await endNotes(tester);
  });

  testWidgets('a folder over the workouts goes before the first folder', (
    tester,
  ) async {
    final stores = await pumpWorkouts(tester, size: _tall);
    final finger = await lift(tester, 'Short days, 3 workouts');
    await carryTo(tester, finger, _centre(tester, _pull));
    await letGo(tester, finger);
    expect(stores.plans.folders.map((f) => f.name), ['Short days', 'Travel']);
    expect(placesOf(stores)[''], _start['']);
    await endNotes(tester);
  });

  testWidgets('let go on New folder, it moves into the one that is named', (
    tester,
  ) async {
    final stores = await pumpWorkouts(tester, size: _tall);
    await tap(tester, _push);
    final finger = await lift(tester, _push);
    await carryTo(tester, finger, tester.getCenter(find.byType(NewFolderSpot)));
    await letGo(tester, finger);
    expect(placesOf(stores), _start);

    await tester.enterText(find.byType(TextField), 'Winter');
    await tester.pumpAndSettle();
    await tap(tester, 'Save');
    expect(placesOf(stores)['Winter'], ['Push day']);
    expect(find.text('Push day moved to Winter'), findsOneWidget);

    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(placesOf(stores), _start);
    await endNotes(tester);
  });
}
