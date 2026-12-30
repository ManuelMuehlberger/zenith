import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/app/app_shell.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/domain/plan.dart';
import 'package:zenith/domain/session.dart';
import 'package:zenith/domain/stores.dart';
import 'package:zenith/features/exercises/exercise_library_page.dart';
import 'package:zenith/features/plan/plan_page.dart';
import 'package:zenith/features/running/running_workout_page.dart';
import 'package:zenith/features/workouts/carriable.dart';
import 'package:zenith/features/workouts/folder_stack.dart';
import 'package:zenith/features/workouts/page_cards.dart';
import 'package:zenith/features/workouts/workout_card.dart';
import 'package:zenith/features/workouts/workouts_page.dart';
import 'package:zenith/ui/cover.dart';
import 'package:zenith/ui/first_workout.dart';
import 'package:zenith/ui/navigation.dart';
import 'package:zenith/ui/surfaces.dart';

import '../../helpers/redesign_checks.dart';
import 'workouts_harness.dart';

/// How often a cover is painted while [act] runs.
Future<int> _coverPaints(Future<void> Function() act) async {
  var paints = 0;
  debugOnProfilePaint = (object) {
    if (object is RenderCustomPaint &&
        '${object.painter.runtimeType}' == '_CoverPainter') {
      paints++;
    }
  };
  try {
    await act();
  } finally {
    debugOnProfilePaint = null;
  }
  return paints;
}

/// Nothing is running and nothing can be started.
class _NoStart extends ChangeNotifier implements SessionStore {
  @override
  RunningWorkout? get current => null;

  @override
  Future<void> start(WorkoutPlan plan) async => throw const SampleFailure();

  @override
  Object? noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// [count] exercises, taken from all sample workouts in turn.
List<PlannedExercise> _exercises(int count) {
  final all = [
    for (final plan in sampleStores().plans.plans) ...plan.exercises,
  ];
  return [for (var i = 0; i < count; i++) all[i % all.length]];
}

/// Three workouts, of which the one at [at] has [exercises] or is the
/// ready-made Leg day. With [folder] they are all in one.
Future<(SampleStores, String)> _threeWorkouts({
  required int at,
  int? exercises,
  bool running = false,
  bool folder = false,
}) async {
  final stores = sampleStores(
    running ? SampleVariant.running : SampleVariant.full,
  );
  for (final plan in [...stores.plans.plans]) {
    await stores.plans.deletePlan(plan.id);
  }
  for (final old in [...stores.plans.folders]) {
    await stores.plans.removeFolder(old.id);
  }
  final folderId = folder
      ? (await stores.plans.createFolder('Trips')).id
      : null;
  if (exercises == null) {
    await stores.plans.addStarter(StarterPlan.pushPullLegs);
    final ready = [...stores.plans.plans];
    final leg = ready.removeLast();
    ready.insert(at, leg);
    for (final plan in ready) {
      await stores.plans.movePlan(plan.id, folderId: folderId);
    }
    return (stores, leg.id);
  }
  late String long;
  for (var i = 0; i < 3; i++) {
    final plan = await addPlan(stores, 'Workout $i', folderId: folderId);
    if (i != at) continue;
    long = plan.id;
    await stores.plans.savePlan(
      WorkoutPlan(
        id: plan.id,
        name: plan.name,
        style: plan.style,
        color: plan.color,
        folderId: folderId,
        exercises: _exercises(exercises),
      ),
    );
  }
  return (stores, long);
}

/// Opens the card of the workout [id] and scrolls the page to its end.
Future<void> _openAndScrollToEnd(WidgetTester tester, String id) async {
  final card = find.byKey(ValueKey(id));
  if (find
      .descendant(of: card, matching: control('Start workout'))
      .evaluate()
      .isEmpty) {
    final head = find
        .descendant(of: card, matching: find.byType(WorkoutCover))
        .first;
    await tester.ensureVisible(head);
    await tester.pumpAndSettle();
    await tester.tap(head);
    await tester.pumpAndSettle();
  }
  final position = tester
      .state<ScrollableState>(
        find
            .descendant(
              of: find.byType(WorkoutsPage),
              matching: find.byType(Scrollable),
            )
            .first,
      )
      .position;
  position.jumpTo(position.maxScrollExtent);
  await tester.pumpAndSettle();
}

/// Start workout and Edit show in full.
void _expectButtons() {
  for (final label in ['Start workout', 'Edit']) {
    for (final edge in [Alignment.topCenter, Alignment.bottomCenter]) {
      // Just inside the button, its edge itself is not part of it.
      final at = Alignment(0, edge.y * 0.9);
      expect(control(label).hitTestable(at: at), findsOneWidget, reason: label);
    }
  }
}

void main() {
  for (final (name, exercises, scale) in [
    ('11 exercises', 11, 1.0),
    ('19 exercises', 19, 1.0),
    ('Leg day at 130%', null, 1.3),
    ('Leg day at 200%', null, 2.0),
  ]) {
    for (final at in [0, 1, 2]) {
      testWidgets('the end of the scroll shows the buttons, $name, card $at', (
        tester,
      ) async {
        final (stores, id) = await _threeWorkouts(at: at, exercises: exercises);
        await pumpWorkouts(tester, stores: stores, textScale: scale);
        await _openAndScrollToEnd(tester, id);

        _expectButtons();
        await tester.tap(control('Edit'));
        await tester.pumpAndSettle();
        expect(tester.widget<PlanPage>(find.byType(PlanPage)).planId, id);

        await tap(tester, 'Back');
        await _openAndScrollToEnd(tester, id);
        await tester.tap(control('Start workout'));
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        expect(stores.session.current?.planId, id);
      });

      testWidgets('and above the running bar, $name, card $at', (tester) async {
        final (stores, id) = await _threeWorkouts(
          at: at,
          exercises: exercises,
          running: true,
        );
        await pumpZ(tester, const AppShell(), stores: stores, textScale: scale);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Workouts').last);
        await tester.pumpAndSettle();
        await _openAndScrollToEnd(tester, id);

        expect(find.byType(ZRunningBar), findsOneWidget);
        _expectButtons();
        await tester.tap(control('Edit'));
        await tester.pumpAndSettle();
        expect(tester.widget<PlanPage>(find.byType(PlanPage)).planId, id);
      });
    }
  }

  testWidgets('the end of the scroll shows the buttons inside a folder', (
    tester,
  ) async {
    final (stores, id) = await _threeWorkouts(
      at: 1,
      exercises: 19,
      folder: true,
    );
    await pumpWorkouts(tester, stores: stores);
    await tap(tester, 'Trips, 3 workouts');
    await _openAndScrollToEnd(tester, id);

    _expectButtons();
  });

  testWidgets('shows the stack, the folders and the tiles', (tester) async {
    await pumpWorkouts(tester);

    for (final name in ['Push day, Wed 16 Dec', 'Leg day, Yesterday']) {
      expect(control(name), findsOneWidget);
    }
    expect(find.byType(FolderStack), findsNWidgets(2));
    // The first card is open.
    expect(find.text('Bench press'), findsOneWidget);
    expect(control('Start workout'), findsOneWidget);
    expect(control('Empty workout'), findsOneWidget);
    expect(control('Exercises'), findsOneWidget);
    // Places of the picture.
    expect(tester.getTopLeft(find.byType(WorkoutCard).at(1)).dy, 410);
    expect(tester.getTopLeft(find.byType(FolderStack).first).dy, 576);
    expect(tester.getTopLeft(find.byType(BottomTiles)).dy, 818);
  });

  testWidgets('it ends as the page of a tab', (tester) async {
    await pumpWorkouts(tester);

    expect(tester.widget<ZPage>(find.byType(ZPage)).inTab, isTrue);
  });

  testWidgets('a tap on another card opens it, one on it closes it', (
    tester,
  ) async {
    await pumpWorkouts(tester);

    await tap(tester, 'Pull day, Sat 19 Dec');
    expect(find.text('Barbell row'), findsOneWidget);
    expect(find.text('Bench press'), findsNothing);

    await tap(tester, 'Pull day, Sat 19 Dec');
    expect(find.text('Barbell row'), findsNothing);
    expect(control('Start workout'), findsNothing);
  });

  testWidgets('opening and scrolling repaint no cover and build one page', (
    tester,
  ) async {
    final stores = sampleStores();
    for (var i = 0; i < 17; i++) {
      await addPlan(stores, 'Workout $i');
    }
    await pumpWorkouts(tester, stores: stores);
    var pages = 0;
    debugOnRebuildDirtyWidget = (element, _) {
      if (element.widget is WorkoutsPage || element.widget is WorkoutCard) {
        pages++;
      }
    };
    addTearDown(() => debugOnRebuildDirtyWidget = null);

    expect(await _coverPaints(() => scrollBy(tester, 300)), 0);
    expect(await _coverPaints(() => scrollBy(tester, -300)), 0);
    expect(
      await _coverPaints(() async {
        await tester.tap(control('Pull day, Sat 19 Dec'));
        await tester.pumpAndSettle();
      }),
      0,
    );
    debugOnRebuildDirtyWidget = null;
    expect(pages, 0);
  });

  testWidgets('without workouts it offers to create the first one', (
    tester,
  ) async {
    await pumpWorkouts(tester, stores: sampleStores(SampleVariant.empty));

    expect(find.byType(WorkoutCard), findsNothing);
    expect(find.text('Create your first workout'), findsOneWidget);
    expect(tester.getTopLeft(find.byType(FirstWorkoutCard)).dy, 68);

    await tap(tester, 'Create workout');
    expect(tester.widget<PlanPage>(find.byType(PlanPage)).planId, isNull);
  });

  testWidgets('ready-made workouts fill the empty page', (tester) async {
    await pumpWorkouts(tester, stores: sampleStores(SampleVariant.empty));
    await tap(tester, 'See ready-made workouts');
    await tester.tap(find.text('Upper, lower'));
    await tester.pumpAndSettle();

    expect(find.byType(FirstWorkoutCard), findsNothing);
    expect(control('Start workout'), findsOneWidget);
  });

  testWidgets('one workout is open and ends the stack', (tester) async {
    final stores = sampleStores(SampleVariant.empty);
    await addPlan(stores, 'Only one');
    await pumpWorkouts(tester, stores: stores);

    expect(find.byType(FirstWorkoutCard), findsNothing);
    expect(control('Start workout'), findsOneWidget);
    // No card covers it, so the room below the buttons is the short one.
    expect(tester.getBottomLeft(find.byType(WorkoutCard)).dy, 68 + 342);
    expect(tester.getTopLeft(find.byType(BottomTiles)).dy, 68 + 342 + 14);
  });

  testWidgets('twenty workouts with long names scroll to the last', (
    tester,
  ) async {
    final stores = sampleStores(SampleVariant.empty);
    const long = 'A very long name of a workout that has to take two lines';
    for (var i = 1; i <= 20; i++) {
      await addPlan(stores, '$long $i');
    }
    await pumpWorkouts(tester, stores: stores);
    expect(tester.takeException(), isNull);

    await tap(tester, '$long 20');
    await tester.ensureVisible(control('Start workout'));
    await tester.pumpAndSettle();
    expect(tester.getRect(control('Start workout')).bottom, lessThan(844));
    expect(tester.takeException(), isNull);
  });

  testWidgets('Start workout starts it and opens it', (tester) async {
    final stores = await pumpWorkouts(tester);

    await tester.tap(control('Start workout'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(stores.session.current?.name, 'Push day');
    expect(find.byType(RunningWorkoutPage), findsOneWidget);
  });

  testWidgets('Empty workout starts one without exercises', (tester) async {
    final stores = await pumpWorkouts(tester);

    await tester.ensureVisible(control('Empty workout'));
    await tester.pumpAndSettle();
    await tester.tap(control('Empty workout'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(stores.session.current?.exercises, isEmpty);
    expect(find.byType(RunningWorkoutPage), findsOneWidget);
  });

  testWidgets('a start that fails says so', (tester) async {
    final sample = sampleStores();
    await pumpWorkouts(
      tester,
      stores: AppStores(
        profile: sample.profile,
        exercises: sample.exercises,
        plans: sample.plans,
        session: _NoStart(),
        history: sample.history,
        insights: sample.insights,
        backup: sample.backup,
        now: sample.now,
      ),
    );

    await tester.tap(control('Start workout'));
    await tester.pumpAndSettle();

    expect(find.text("Couldn't start the workout"), findsOneWidget);
    expect(find.byType(RunningWorkoutPage), findsNothing);
    await endNotes(tester);
  });

  testWidgets('Edit and Exercises open their pages', (tester) async {
    await pumpWorkouts(tester);
    await tap(tester, 'Edit');
    expect(tester.widget<PlanPage>(find.byType(PlanPage)).planId, 'push-day');

    await tap(tester, 'Back');
    await tester.pumpAndSettle();
    await tap(tester, 'Exercises');
    expect(find.byType(ExerciseLibraryPage), findsOneWidget);
  });

  testWidgets('the plus creates a workout', (tester) async {
    await pumpWorkouts(tester);
    await tap(tester, 'New workout or folder');
    await tap(tester, 'Workout');

    expect(tester.widget<PlanPage>(find.byType(PlanPage)).planId, isNull);
  });

  testWidgets('the plus creates a folder, which opens', (tester) async {
    await pumpWorkouts(tester);
    await tap(tester, 'New workout or folder');
    await tap(tester, 'Folder');
    await tester.enterText(find.byType(TextField), '  Winter ');
    await tester.pumpAndSettle();
    await tap(tester, 'Save');

    expect(find.byType(FolderStack), findsNWidgets(3));
    expect(control('Edit folder Winter'), findsOneWidget);
    expect(find.text('Hold a workout to move it here'), findsOneWidget);
    expect(control('Winter, Empty'), findsOneWidget);
    // Opening a folder closes the open card.
    expect(control('Start workout'), findsNothing);
  });

  testWidgets('a removed folder comes back with Undo', (tester) async {
    final stores = await pumpWorkouts(tester);
    await tap(tester, 'Travel, 2 workouts');
    await tap(tester, 'Edit folder Travel');
    await tap(tester, 'Remove folder');

    expect(find.text('Folder removed, workouts kept'), findsOneWidget);
    expect(find.byType(FolderStack), findsOneWidget);
    // Its workouts are on the stack now.
    expect(control('Holiday, no gym'), findsOneWidget);

    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(find.byType(FolderStack), findsNWidgets(2));
    expect(
      stores.plans.plans.where((plan) => plan.folderId == 'travel'),
      hasLength(2),
    );
    await endNotes(tester);
  });

  testWidgets('large text on a narrow screen fits', (tester) async {
    final stores = sampleStores();
    await expectFitsLargeText(tester, const WorkoutsPage(), stores: stores);
    await tap(tester, 'Travel, 2 workouts');
    await tap(tester, 'Holiday, no gym');
    expect(tester.takeException(), isNull);
    await scrollBy(tester, 600);
    expect(tester.takeException(), isNull);
  });

  testWidgets('large text without workouts fits', (tester) async {
    await expectFitsLargeText(
      tester,
      const WorkoutsPage(),
      stores: sampleStores(SampleVariant.empty),
    );
  });

  testWidgets('every target is large enough and labelled', (tester) async {
    await pumpWorkouts(tester, size: const Size(390, 1100));
    await expectAccessibleTargets(tester);
    await tap(tester, 'Travel, 2 workouts');
    await expectAccessibleTargets(tester);
  });

  testWidgets('with reduced motion the end state is there at once', (
    tester,
  ) async {
    await expectStillWhenCalm(
      tester,
      const WorkoutsPage(),
      stores: sampleStores(),
    );
    await tester.tap(control('Travel, 2 workouts'));
    await tester.pump();

    expect(tester.hasRunningAnimations, isFalse);
    expect(find.byType(WorkoutCover), findsNWidgets(5));
    expect(control('Holiday, no gym'), findsOneWidget);
  });

  testWidgets('a card names the next weight and the range', (tester) async {
    final stores = sampleStores();
    final plan = stores.plans.plans.first;
    await stores.plans.savePlan(
      WorkoutPlan(
        id: plan.id,
        name: plan.name,
        style: plan.style,
        color: plan.color,
        exercises: [
          plan.exercises.first.copyWith(way: WeightWay.climbs, topReps: 12),
          ...plan.exercises.skip(1),
        ],
      ),
    );

    await pumpWorkouts(tester, stores: stores, size: const Size(320, 1100));

    expect(find.text('4 × 8 to 12'), findsOneWidget);
    expect(find.text('60 kg'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('back puts down what is carried, at its old place', (
    tester,
  ) async {
    final stores = await pumpWorkouts(tester);
    final before = placesOf(stores);
    final finger = await lift(tester, 'Leg day, Yesterday');
    await carryTo(
      tester,
      finger,
      tester.getCenter(control('Travel, 2 workouts')),
    );
    expect(find.byType(CarriedCard), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(CarriedCard), findsNothing);
    await finger.moveBy(const Offset(0, 30));
    await finger.up();
    await tester.pumpAndSettle();
    expect(placesOf(stores), before);
  });
}
