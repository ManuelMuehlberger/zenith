import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/domain/plan.dart';
import 'package:zenith/domain/stores.dart';
import 'package:zenith/features/workouts/carriable.dart';
import 'package:zenith/features/workouts/folder_stack.dart';
import 'package:zenith/features/workouts/page_cards.dart';
import 'package:zenith/features/workouts/workout_card.dart';
import 'package:zenith/theme/zenith_tokens.dart';

import 'workouts_harness.dart';

const _tall = Size(390, 1100);

/// Moves nothing.
class _Refuses implements PlanStore {
  _Refuses(this.inner);
  final PlanStore inner;

  @override
  String? get coverFolder => null;
  @override
  List<WorkoutPlan> get plans => inner.plans;
  @override
  List<PlanFolder> get folders => inner.folders;
  @override
  void addListener(VoidCallback listener) => inner.addListener(listener);
  @override
  void removeListener(VoidCallback listener) => inner.removeListener(listener);

  @override
  Future<Undo> movePlan(String id, {String? folderId, String? before}) async =>
      throw const SampleFailure();
  @override
  Future<Undo> moveFolder(String id, {String? before}) async =>
      throw const SampleFailure();

  @override
  Object? noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Three workouts and [more] outside of folders.
Future<SampleStores> _long(int more) async {
  final stores = sampleStores();
  for (var i = 0; i < more; i++) {
    await addPlan(stores, 'Workout $i');
  }
  return stores;
}

Offset _centre(WidgetTester tester, String label) =>
    tester.getCenter(control(label).first);

/// The names on the page from top to bottom, a folder after its workouts.
List<String> _shown(WidgetTester tester) {
  final cards = [
    for (final element in find.byType(WorkoutCard).evaluate())
      (
        (element.widget as WorkoutCard).plan.name,
        tester.getTopLeft(find.byWidget(element.widget)).dy,
      ),
  ]..sort((a, b) => a.$2.compareTo(b.$2));
  return [for (final (name, _) in cards) name];
}

void main() {
  testWidgets('from the cards pushed together at the top it comes out alone', (
    tester,
  ) async {
    for (final calm in [false, true]) {
      final stores = await _long(12);
      await pumpWorkouts(tester, stores: stores, calm: calm);
      await tap(tester, 'Push day, Wed 16 Dec');
      // With reduced motion none are held at the top.
      await scrollBy(tester, calm ? 500 : 540);
      final names = placesOf(stores)[''];
      // The last one held at the top, over all those before.
      final finger = await lift(tester, 'Workout 4', edge: true);
      expect(find.byType(CarriedCard), findsOneWidget);
      await finger.moveBy(const Offset(0, 2));
      await tester.pumpAndSettle();
      await letGo(tester, finger);
      expect(placesOf(stores)[''], names, reason: 'calm $calm');

      final again = await lift(tester, 'Workout 4', edge: true);
      await again.moveBy(const Offset(0, 76));
      await tester.pumpAndSettle();
      await letGo(tester, again);
      expect(placesOf(stores)['']!.sublist(6, 10), [
        'Workout 3',
        'Workout 5',
        'Workout 4',
        'Workout 6',
      ], reason: 'calm $calm');
      await endNotes(tester);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('an open folder closes and stays where it was', (tester) async {
    for (final scroll in [0.0, 300.0]) {
      final stores = await _long(8);
      await pumpWorkouts(tester, stores: stores);
      await tester.ensureVisible(control('Short days, 3 workouts'));
      await tap(tester, 'Short days, 3 workouts');
      await scrollBy(tester, scroll);
      await tester.ensureVisible(control('Short days, 3 workouts'));
      await tester.pumpAndSettle();
      final finger = await lift(tester, 'Short days, 3 workouts');
      expect(find.byType(CarriedCard), findsOneWidget);
      await finger.moveBy(const Offset(0, 2));
      await tester.pumpAndSettle();
      await letGo(tester, finger);
      expect(stores.plans.folders.map((f) => f.name), ['Travel', 'Short days']);
      expect(control('Close Short days'), findsNothing);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('the page follows at its lower edge', (tester) async {
    final stores = await _long(14);
    await pumpWorkouts(tester, stores: stores);
    final finger = await lift(tester, 'Push day, Wed 16 Dec');
    final position = tester
        .state<ScrollableState>(find.byType(Scrollable).first)
        .position;
    await carryTo(tester, finger, const Offset(200, 830));
    for (var i = 0; i < 300; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(position.pixels, closeTo(position.maxScrollExtent, 1));
    final travel = _centre(tester, 'Travel, 2 workouts');
    await carryTo(tester, finger, travel, from: const Offset(200, 830));
    await letGo(tester, finger);
    expect(placesOf(stores)['Travel']!.last, 'Push day');
    await endNotes(tester);
  });

  testWidgets('a folder that closes above does not take the place away', (
    tester,
  ) async {
    final stores = await _long(0);
    for (var i = 0; i < 8; i++) {
      await addPlan(stores, 'Trip $i', folderId: 'travel');
    }
    await pumpWorkouts(tester, stores: stores);
    await tap(tester, 'Travel, 10 workouts');
    await tester.ensureVisible(control('Trip 7'));
    await scrollBy(tester, 200);
    final finger = await lift(tester, 'Trip 7');
    final days = _centre(tester, 'Short days, 3 workouts');
    await carryTo(tester, finger, days);
    await tester.pump(const Duration(milliseconds: 800));
    await tester.pumpAndSettle();
    await finger.moveBy(const Offset(0, 10));
    await tester.pumpAndSettle();
    await letGo(tester, finger);

    expect(placesOf(stores)['Short days'], contains('Trip 7'));
    expect(control('Close Travel'), findsNothing);
    expect(control('Close Short days'), findsOneWidget);
    expect(control('Trip 7').hitTestable(), findsOneWidget);
    await endNotes(tester);
  });

  testWidgets('all workouts can go into folders and out again', (tester) async {
    final stores = sampleStores();
    await pumpWorkouts(tester, stores: stores, size: _tall, calm: true);
    for (final label in [
      'Push day, Wed 16 Dec',
      'Pull day, Sat 19 Dec',
      'Leg day, Yesterday',
    ]) {
      final finger = await lift(tester, label);
      await carryTo(
        tester,
        finger,
        tester.getCenter(find.byType(FolderStack).first) + const Offset(0, 20),
      );
      await letGo(tester, finger);
    }
    expect(placesOf(stores)[''], isEmpty);

    await tap(tester, 'Travel, 5 workouts');
    final finger = await lift(tester, 'Pull day, Sat 19 Dec');
    await carryTo(tester, finger, const Offset(200, 50));
    await letGo(tester, finger);
    expect(placesOf(stores)[''], ['Pull day']);
    expect(placesOf(stores)['Travel'], hasLength(4));
    await endNotes(tester);
  });

  testWidgets('with no workout outside, one is pulled over the top', (
    tester,
  ) async {
    final stores = sampleStores();
    for (final plan in [...stores.plans.plans]) {
      await stores.plans.movePlan(plan.id, folderId: 'travel');
    }
    await stores.plans.createFolder('Winter');
    final last = stores.plans.plans.first;
    await pumpWorkouts(tester, stores: stores, size: _tall);
    for (final plan in [...stores.plans.plans.skip(1)]) {
      await stores.plans.deletePlan(plan.id);
    }
    await tester.pumpAndSettle();
    await tap(tester, 'Travel, 1 workout');
    final label = RegExp('^${last.name}');
    final from = tester.getCenter(find.bySemanticsLabel(label).first);

    Future<void> pull(double by) async {
      final finger = await tester.startGesture(from);
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      // It is held already.
      expect(find.text('Hold a workout to move it here'), findsNothing);
      await carryTo(tester, finger, from - Offset(0, by), from: from);
      await letGo(tester, finger);
    }

    // A finger that is not quite still leaves it there.
    for (final by in [3.0, 10.0, -10.0]) {
      await pull(by);
      expect(placesOf(stores)['Travel'], [last.name], reason: '$by');
    }
    await pull(32);
    expect(placesOf(stores)[''], [last.name]);
    expect(find.text('Hold a workout to move it here'), findsOneWidget);
    await endNotes(tester);
  });

  testWidgets('an empty folder takes a workout by place', (tester) async {
    final stores = sampleStores();
    await stores.plans.createFolder('Winter');
    await pumpWorkouts(tester, stores: stores, size: _tall);
    await tap(tester, 'Winter, Empty');
    final finger = await lift(tester, 'Push day, Wed 16 Dec');
    await carryTo(tester, finger, _centre(tester, 'Winter, Empty'));
    await letGo(tester, finger);
    expect(placesOf(stores)['Winter'], ['Push day']);
    expect(control('Winter, 1 workout'), findsOneWidget);
    await endNotes(tester);
  });

  testWidgets('a move that is not stored goes back and says so', (
    tester,
  ) async {
    final sample = sampleStores();
    final stores = AppStores(
      profile: sample.profile,
      exercises: sample.exercises,
      plans: _Refuses(sample.plans),
      session: sample.session,
      history: sample.history,
      insights: sample.insights,
      backup: sample.backup,
      now: sample.now,
    );
    await pumpWorkouts(tester, stores: stores, size: _tall);
    final before = _shown(tester);
    final finger = await lift(tester, 'Leg day, Yesterday');
    await carryTo(tester, finger, _centre(tester, 'Travel, 2 workouts'));
    await letGo(tester, finger);
    expect(find.text("Couldn't move Leg day"), findsOneWidget);
    expect(_shown(tester), before);

    // It can be tried again.
    final folder = await lift(tester, 'Short days, 3 workouts');
    await carryTo(tester, folder, _centre(tester, 'Travel, 2 workouts'));
    await letGo(tester, folder);
    expect(find.text("Couldn't move Short days"), findsOneWidget);
    await endNotes(tester);
  });

  testWidgets('a gesture that is taken away changes nothing', (tester) async {
    final stores = await pumpWorkouts(tester, size: _tall);
    final before = placesOf(stores);
    final finger = await lift(tester, 'Leg day, Yesterday');
    await carryTo(tester, finger, _centre(tester, 'Travel, 2 workouts'));
    await finger.cancel();
    await tester.pumpAndSettle();
    expect(find.byType(CarriedCard), findsNothing);
    expect(placesOf(stores), before);
  });

  testWidgets('a workout that is deleted meanwhile is let go', (tester) async {
    final stores = await pumpWorkouts(tester, size: _tall);
    final finger = await lift(tester, 'Leg day, Yesterday');
    final id = stores.plans.plans.firstWhere((p) => p.name == 'Leg day').id;
    await stores.plans.deletePlan(id);
    await tester.pumpAndSettle();
    expect(find.byType(CarriedCard), findsNothing);
    await finger.moveBy(const Offset(0, 40));
    await letGo(tester, finger);
    expect(tester.takeException(), isNull);
    expect(placesOf(stores)[''], ['Push day', 'Pull day']);
  });

  testWidgets('a second finger neither carries nor opens anything', (
    tester,
  ) async {
    final stores = await pumpWorkouts(tester, size: _tall);
    final before = placesOf(stores);
    final first = await lift(tester, 'Leg day, Yesterday');
    final second = await tester.startGesture(
      _centre(tester, 'Pull day, Sat 19 Dec'),
      pointer: 9,
    );
    await tester.pump(const Duration(milliseconds: 500));
    await second.moveBy(const Offset(0, 300));
    await second.up();
    await tester.pumpAndSettle();
    expect(find.byType(CarriedCard), findsOneWidget);
    await letGo(tester, first);
    expect(placesOf(stores), before);
  });

  testWidgets('scrolling and tapping work as before', (tester) async {
    final stores = await _long(12);
    await pumpWorkouts(tester, stores: stores);
    await tester.drag(control('Leg day, Yesterday'), const Offset(0, -200));
    await tester.pumpAndSettle();
    expect(find.byType(CarriedCard), findsNothing);
    final position = tester
        .state<ScrollableState>(find.byType(Scrollable).first)
        .position;
    expect(position.pixels, greaterThan(100));
  });

  testWidgets('large text on a narrow screen: every place is reached', (
    tester,
  ) async {
    final stores = sampleStores();
    await pumpWorkouts(
      tester,
      stores: stores,
      size: const Size(360, 1800),
      textScale: 2,
    );
    await tap(tester, 'Push day, Wed 16 Dec');
    final finger = await lift(tester, 'Push day, Wed 16 Dec');
    expect(tester.takeException(), isNull);
    await carryTo(tester, finger, _centre(tester, 'Leg day, Yesterday'));
    await letGo(tester, finger);
    expect(placesOf(stores)[''], ['Pull day', 'Leg day', 'Push day']);
    final again = await lift(tester, 'Pull day, Sat 19 Dec');
    await carryTo(tester, again, _centre(tester, 'Short days, 3 workouts'));
    expect(tester.takeException(), isNull);
    await letGo(tester, again);
    expect(placesOf(stores)['Short days']!.last, 'Pull day');
    await endNotes(tester);
  });

  testWidgets('with reduced motion only the card moves', (tester) async {
    final stores = await pumpWorkouts(tester, size: _tall, calm: true);
    final finger = await tester.startGesture(
      _centre(tester, 'Leg day, Yesterday'),
    );
    await tester.pump(const Duration(milliseconds: 360));
    await tester.pump();
    expect(tester.hasRunningAnimations, isFalse);
    await finger.moveTo(_centre(tester, 'Travel, 2 workouts'));
    await tester.pump();
    await tester.pump();
    expect(tester.hasRunningAnimations, isFalse);
    await finger.up();
    await tester.pump();
    expect(placesOf(stores)['Travel']!.last, 'Leg day');
    await endNotes(tester);
  });

  testWidgets('a screen reader moves workouts and folders by one', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final stores = await pumpWorkouts(tester, size: _tall);
    List<String> actions(String label) => [
      for (final id
          in tester
                  .getSemantics(control(label).first)
                  .getSemanticsData()
                  .customSemanticsActionIds ??
              const <int>[])
        CustomSemanticsAction.getAction(id)!.label!,
    ];
    void act(String label, String action) {
      final node = tester.getSemantics(control(label).first);
      node.owner!.performAction(
        node.id,
        SemanticsAction.customAction,
        CustomSemanticsAction.getIdentifier(
          CustomSemanticsAction(label: action),
        ),
      );
    }

    expect(actions('Push day, Wed 16 Dec'), ['Move down']);
    expect(
      actions('Pull day, Sat 19 Dec'),
      unorderedEquals(['Move up', 'Move down']),
    );
    expect(actions('Leg day, Yesterday'), ['Move up']);
    act('Push day, Wed 16 Dec', 'Move down');
    await tester.pumpAndSettle();
    expect(placesOf(stores)[''], ['Pull day', 'Push day', 'Leg day']);
    // The open one stays open.
    expect(find.text('Bench press'), findsOneWidget);
    act('Push day, Wed 16 Dec', 'Move down');
    await tester.pumpAndSettle();
    expect(placesOf(stores)[''], ['Pull day', 'Leg day', 'Push day']);
    act('Short days, 3 workouts', 'Move up');
    await tester.pumpAndSettle();
    expect(stores.plans.folders.first.name, 'Short days');
    expect(find.text('Short days moved'), findsOneWidget);
    await endNotes(tester);
    semantics.dispose();
  });

  testWidgets('what is carried is drawn once and its room is where it lands', (
    tester,
  ) async {
    await pumpWorkouts(tester, size: _tall);
    await tap(tester, 'Push day, Wed 16 Dec');
    final finger = await lift(tester, 'Leg day, Yesterday');
    await carryTo(tester, finger, _centre(tester, 'Pull day, Sat 19 Dec'));
    await finger.up();
    await tester.pump();
    // Just before it lands and right after.
    for (var time = 0; time < 240; time += 16) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    final landing = tester.getTopLeft(find.byType(CarriedCard)).dy;
    final ghost = tester.getTopLeft(
      find.descendant(
        of: find.byType(CarriedCard),
        matching: find.byType(WorkoutCard),
      ),
    );
    await tester.pump(const Duration(milliseconds: 20));
    await tester.pump();
    expect(find.byType(CarriedCard), findsNothing);
    final card = tester.getTopLeft(find.byType(WorkoutCard).at(1));
    expect(landing, 0);
    expect((ghost - card).distance, lessThan(1.5));
    await endNotes(tester);
  });

  testWidgets('after many random moves the page shows what is stored', (
    tester,
  ) async {
    final random = math.Random(
      const int.fromEnvironment('SEED', defaultValue: 7),
    );
    final stores = await _long(5);
    await pumpWorkouts(tester, stores: stores);
    final all = {for (final plan in stores.plans.plans) plan.id};
    for (var round = 0; round < 60; round++) {
      final heads = find.byType(Carriable).hitTestable();
      final from = heads.at(random.nextInt(heads.evaluate().length));
      final finger = await tester.startGesture(tester.getCenter(from));
      await tester.pump(const Duration(milliseconds: 360));
      for (var step = 0; step < 3; step++) {
        final to = Offset(
          60 + random.nextDouble() * 270,
          40 + random.nextDouble() * 800,
        );
        await finger.moveTo(to);
        await tester.pump(const Duration(milliseconds: 60));
        await finger.moveTo(to + const Offset(0, 3));
        await tester.pump(Duration(milliseconds: random.nextInt(1200)));
      }
      random.nextInt(8) == 0 ? await finger.cancel() : await finger.up();
      await tester.pumpAndSettle();
      if (find.byType(TextField).evaluate().isNotEmpty) {
        if (random.nextBool()) {
          await tester.enterText(find.byType(TextField), 'Folder $round');
          await tester.pumpAndSettle();
          await tester.tap(control('Save'));
        } else {
          Navigator.of(tester.element(find.byType(TextField))).pop();
        }
        await tester.pumpAndSettle();
      }
      expect(tester.takeException(), isNull, reason: 'round $round');
      expect(find.byType(CarriedCard), findsNothing, reason: 'round $round');
      expect({for (final plan in stores.plans.plans) plan.id}, all);
      expect(stores.plans.plans, hasLength(all.length));
      final loose = placesOf(stores)[''];
      expect(
        _shown(tester).where(loose!.contains),
        loose,
        reason: 'round $round',
      );
    }
    await endNotes(tester);
  });

  test('a card is held shorter than the phone usually waits', () {
    expect(ZMotion.lift, lessThan(kLongPressTimeout));
  });

  testWidgets('without folders there is only the new one', (tester) async {
    final stores = sampleStores(SampleVariant.empty);
    await addPlan(stores, 'Only one');
    await pumpWorkouts(tester, stores: stores);
    final finger = await lift(tester, 'Only one');
    await carryTo(tester, finger, tester.getCenter(find.byType(NewFolderSpot)));
    await letGo(tester, finger);
    expect(find.byType(TextField), findsOneWidget);
  });
}
