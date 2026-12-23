import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/app/app_scope.dart';
import 'package:zenith/dev/sample_session_store.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/domain/exercise.dart';
import 'package:zenith/domain/plan.dart';
import 'package:zenith/domain/session.dart';
import 'package:zenith/domain/stores.dart';
import 'package:zenith/features/running/running_workout_page.dart';

import '../scene.dart';

Widget _page() => const RunningWorkoutPage();

const _running = SampleVariant.running;

AppStores _stores(WidgetTester tester) =>
    AppScope.of(tester.element(find.byType(RunningWorkoutPage)));

Future<void> _tap(WidgetTester tester, String label) async {
  await tester.tap(find.bySemanticsLabel(label).first);
  await tester.pumpAndSettle();
}

/// The set after the current one logged, so that the rest has just started.
Future<void> _logNext(WidgetTester tester) => _tap(tester, 'Log set 2');

/// Bench and overhead press done, the incline press open and resting.
Future<void> _exerciseDone(WidgetTester tester) async {
  await _logNext(tester);
  await _tap(tester, 'Log set 3');
}

/// Push day as it is started for the very first time.
Future<void> _first(WidgetTester tester) async {
  final stores = _stores(tester);
  final plan = stores.plans.plans.firstWhere((plan) => plan.id == 'push-day');
  await stores.session.start(
    WorkoutPlan(
      id: plan.id,
      name: plan.name,
      style: plan.style,
      color: plan.color,
      exercises: [
        for (final (index, planned) in plan.exercises.indexed)
          PlannedExercise(
            id: planned.id,
            exercise: planned.exercise,
            restSeconds: planned.restSeconds,
            sets: [
              for (final set in planned.sets)
                SetEntry.strength(reps: set.reps, kg: index == 0 ? 20 : set.kg),
            ],
          ),
      ],
    ),
  );
}

/// Every lift done and the rowing machine 4:12 into 10 minutes.
Future<void> _cardio(WidgetTester tester) async {
  final stores = _stores(tester);
  final session = stores.session;
  session.skipRest();
  for (final exercise in [...session.current!.exercises]) {
    for (final set in exercise.sets) {
      if (set.logged != null) continue;
      await session.logSet(exercise.id, set.planned);
    }
  }
  final data = (session as SampleSessionStore).data;
  final workout = data.running!;
  final rowing = SessionExercise(
    id: 'rowing',
    exercise: stores.exercises.all.firstWhere(
      (e) => e.name == 'Rowing machine',
    ),
    restSeconds: 0,
    sets: const [
      SessionSet(
        id: 'row-1',
        planned: SetEntry.cardio(seconds: 600, level: 0),
        last: SetEntry.cardio(seconds: 624, level: 5),
      ),
    ],
  );
  data
    ..rest = null
    ..running = RunningWorkout(
      id: workout.id,
      planId: workout.planId,
      name: workout.name,
      style: workout.style,
      color: workout.color,
      startedAt: data.now().subtract(const Duration(minutes: 42, seconds: 10)),
      exercises: [...workout.exercises, rowing],
      currentExerciseId: rowing.id,
    )
    ..cardio = CardioClock(
      exerciseId: rowing.id,
      elapsed: const Duration(minutes: 4, seconds: 12),
      runningSince: data.now(),
    )
    ..changed();
}

const runningScenes = <Scene>[
  Scene('workout', page: _page, variant: _running),
  Scene('workout--rest-running', page: _page, variant: _running, act: _rest),
  Scene('workout--edit-set', page: _page, variant: _running, act: _edit),
  Scene(
    'workout--exercise-done',
    page: _page,
    variant: _running,
    act: _exerciseDone,
  ),
  Scene('workout--keypad-weight', page: _page, variant: _running, act: _weight),
  Scene('workout--keypad-reps', page: _page, variant: _running, act: _reps),
  Scene('workout--options', page: _page, variant: _running, act: _options),
  Scene('workout--add-exercise', page: _page, variant: _running, act: _add),
  Scene('workout--finish-early', page: _page, variant: _running, act: _finish),
  Scene(
    'workout-first',
    page: _page,
    variant: SampleVariant.firstDay,
    act: _first,
  ),
  Scene('workout-cardio', page: _page, variant: _running, act: _cardioFromTop),
  Scene(
    'workout-cardio--keypad-time',
    page: _page,
    variant: _running,
    act: _time,
  ),
];

Future<void> _rest(WidgetTester tester) => _logNext(tester);
Future<void> _edit(WidgetTester tester) => _tap(tester, 'Edit set 1');
Future<void> _weight(WidgetTester tester) => _tap(tester, 'Set weight');
Future<void> _reps(WidgetTester tester) => _tap(tester, 'Set reps');
Future<void> _options(WidgetTester tester) => _tap(tester, 'Exercise options');
Future<void> _add(WidgetTester tester) => _tap(tester, 'Add exercise');
Future<void> _finish(WidgetTester tester) => _tap(tester, 'Finish');

/// The reference shows the whole page, not scrolled to the open exercise.
Future<void> _cardioFromTop(WidgetTester tester) async {
  await _cardio(tester);
  await tester.pumpAndSettle();
  await tester.drag(
    find.byType(SingleChildScrollView).first,
    const Offset(0, 1000),
  );
}

Future<void> _time(WidgetTester tester) async {
  await _cardio(tester);
  await tester.pumpAndSettle();
  await _tap(tester, 'Time 4:12, type it in');
}
