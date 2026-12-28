import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/app/app_scope.dart';
import 'package:zenith/dev/sample_session_store.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/domain/plan.dart';
import 'package:zenith/domain/session.dart';
import 'package:zenith/domain/stores.dart';
import 'package:zenith/ui/training/number_field.dart';
import 'package:zenith/features/running/open_set.dart';
import 'package:zenith/features/running/running_workout_page.dart';

import '../../helpers/medals.dart';
import '../../helpers/gold.dart';
import '../scene.dart';

Widget _page() => const RunningWorkoutPage();

const _running = SampleVariant.running;

AppStores _stores(WidgetTester tester) =>
    AppScope.of(tester.element(find.byType(RunningWorkoutPage)));

Future<void> _tap(WidgetTester tester, String label) async {
  await tester.tap(find.bySemanticsLabel(label).first);
  await tester.pumpAndSettle();
}

/// Without the rest, and with the rowing machine at the end.
Future<void> _noRest(WidgetTester tester) async {
  final stores = _stores(tester);
  stores.session.skipRest();
  await _addRowing(stores);
}

Future<void> _addRowing(AppStores stores) async {
  final rowing = stores.exercises.all.firstWhere(
    (e) => e.name == 'Rowing machine',
  );
  if (stores.session.current!.exercises.any(
    (e) => e.exercise.id == rowing.id,
  )) {
    return;
  }
  await stores.session.addExercise(rowing);
}

/// Push day as it is started, before the first set.
Future<void> _start(WidgetTester tester) async {
  final stores = _stores(tester);
  await stores.session.discard();
  final plan = stores.plans.plans.firstWhere((plan) => plan.id == 'push-day');
  await stores.session.start(plan);
  await _addRowing(stores);
  await tester.pumpAndSettle();
  // Up to the start, where the large cover is.
  await tester.drag(
    find.bySemanticsLabel('Current exercise'),
    const Offset(0, 200),
  );
  await tester.pumpAndSettle();
}

/// Push day with a warm-up and a wind-down of the bench press, started.
Future<void> _kinds(WidgetTester tester) async {
  await addKinds(_stores(tester));
  await _start(tester);
}

/// Push day where the bench press climbs, started.
Future<void> _climbing(WidgetTester tester) async {
  final stores = _stores(tester);
  final plan = stores.plans.plans.firstWhere((plan) => plan.id == 'push-day');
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
  await _start(tester);
}

Future<void> _weight(WidgetTester tester) async {
  await _noRest(tester);
  await tester.pumpAndSettle();
  await _tap(tester, 'Weight');
}

Future<void> _reps(WidgetTester tester) async {
  await _noRest(tester);
  await tester.pumpAndSettle();
  await _tap(tester, 'Reps');
}

/// Far down the grid.
Future<void> _repsLate(WidgetTester tester) async {
  await _noRest(tester);
  await tester.pumpAndSettle();
  tester
      .widget<NumberField>(
        find.byWidgetPredicate((w) => w is NumberField && w.label == 'Reps'),
      )
      .onChanged(33);
  await tester.pumpAndSettle();
  await _tap(tester, 'Reps');
}

Future<void> _wheel(WidgetTester tester) async {
  await _noRest(tester);
  await tester.pumpAndSettle();
  // The arrows stand at the right end of the field.
  final field = tester.getRect(find.bySemanticsLabel('Weight'));
  await tester.tapAt(field.centerRight - const Offset(24, 0));
  await tester.pumpAndSettle();
}

Future<void> _weightBarbell(WidgetTester tester) =>
    _picker(tester, 'Overhead press', 100);

/// Every size switched on, and plates tapped out of order.
Future<void> _weightAllPlates(WidgetTester tester) async {
  final profile = _stores(tester).profile;
  await profile.save(profile.profile!.copyWith(platesOffKg: []));
  await _picker(tester, 'Overhead press', 20);
  for (final size in [20, 10, 15, 20]) {
    await _tap(tester, 'Add two $size kg plates');
  }
}

Future<void> _weightMachine(WidgetTester tester) =>
    _picker(tester, 'Calf raise', 45);
Future<void> _weightDumbbell(WidgetTester tester) =>
    _picker(tester, 'Incline dumbbell', 22);
Future<void> _weightPlates(WidgetTester tester) =>
    _picker(tester, 'Leg press', 140);
Future<void> _weightBodyweight(WidgetTester tester) =>
    _picker(tester, 'Pull-up', 12.5);

/// The weight sheet of the exercise [name], added when the workout has none,
/// with [kg] on its field.
Future<void> _picker(WidgetTester tester, String name, double kg) async {
  await _noRest(tester);
  final stores = _stores(tester);
  final info = stores.exercises.all.firstWhere((e) => e.name == name);
  if (!stores.session.current!.exercises.any((e) => e.exercise.id == info.id)) {
    await stores.session.addExercise(info);
  }
  final exercise = stores.session.current!.exercises.firstWhere(
    (e) => e.exercise.id == info.id,
  );
  await stores.session.selectExercise(exercise.id);
  await tester.pumpAndSettle();
  tester
      .widget<NumberField>(
        find.byWidgetPredicate((w) => w is NumberField && w.label == 'Weight'),
      )
      .onChanged(kg);
  await tester.pumpAndSettle();
  await _tap(tester, 'Weight');
}

Future<void> _options(WidgetTester tester) async {
  await _noRest(tester);
  await tester.pumpAndSettle();
  await _tap(tester, 'Exercise options');
}

Future<void> _switchOut(WidgetTester tester) async {
  await _options(tester);
  await _tap(tester, 'Switch out for');
}

/// Bench and overhead press done, one set of the incline press at 18 kg.
Future<void> _differentWeights(WidgetTester tester) async {
  await _noRest(tester);
  final session = _stores(tester).session;
  for (var i = 0; i < 2; i++) {
    final press = session.current!.exercises[1];
    await session.logSet(press.id, press.sets[i + 1].planned);
  }
  final incline = session.current!.exercises[2];
  await session.logSet(incline.id, incline.sets.first.planned);
  session.skipRest();
}

/// The lateral raise picked up and one place higher.
Future<void> _moving(WidgetTester tester) async {
  await _noRest(tester);
  await tester.pumpAndSettle();
  final finger = await tester.startGesture(
    tester.getCenter(find.bySemanticsLabel('Move Lateral raise')),
  );
  await tester.pumpAndSettle();
  await finger.moveBy(const Offset(0, -76));
  await tester.pumpAndSettle();
}

/// Every lift as far as in the picture, and the rowing machine in the window.
Future<void> _cardio(WidgetTester tester) async {
  await _noRest(tester);
  final session = _stores(tester).session;
  await session.selectExercise(session.current!.exercises.last.id);
}

/// Push day as it is started, with a new best of bench press on the wheel.
Future<void> _newBest(WidgetTester tester) async {
  await _start(tester);
  tester
      .widget<NumberField>(
        find.byWidgetPredicate((w) => w is NumberField && w.label == 'Weight'),
      )
      .onChanged(62.5);
  await tester.pumpAndSettle();
  await drawMedals(tester);
}

/// The break after that set.
Future<void> _restNewBest(WidgetTester tester) async {
  await _newBest(tester);
  await _tap(tester, 'Log set 1');
  await drawMedals(tester);
  await tester.pumpAndSettle();
}

/// The break after a new best that was the last set of the exercise.
Future<void> _restNewBestNext(WidgetTester tester) async {
  await _newBest(tester);
  final session = _stores(tester).session;
  for (var i = 0; i < 3; i++) {
    final bench = session.current!.exercises.first;
    await session.logSet(bench.id, const SetEntry.strength(reps: 8, kg: 60));
    session.skipRest();
    await tester.pumpAndSettle();
  }
  tester
      .widget<NumberField>(
        find.byWidgetPredicate((w) => w is NumberField && w.label == 'Weight'),
      )
      .onChanged(62.5);
  await tester.pumpAndSettle();
  await _tap(tester, 'Log set 4');
  await drawMedals(tester);
  await tester.pumpAndSettle();
}

Future<void> _greatJump(WidgetTester tester) async {
  final session = _stores(tester).session as SampleSessionStore;
  greatJump(session.data);
  await tester.pumpAndSettle();
}

Future<void> _openRow(WidgetTester tester, String set) async {
  await tester.tap(find.bySemanticsLabel(RegExp('^$set, \\d')).first);
  await tester.pumpAndSettle();
}

/// A coming set of the overhead press, open.
Future<void> _comingOpen(WidgetTester tester) async {
  await _noRest(tester);
  await tester.pumpAndSettle();
  await _openRow(tester, 'Set 3');
}

/// The small line of the set that is up, open.
Future<void> _upOpen(WidgetTester tester) async {
  await _noRest(tester);
  await tester.pumpAndSettle();
  await _tap(tester, 'Set 2, change the kind of set');
}

/// A warm-up that is up, its small line open.
Future<void> _warmUpOpen(WidgetTester tester) async {
  await _kinds(tester);
  await _tap(tester, 'Warm-up, change the kind of set');
}

/// A field of the open coming set.
Finder _comingField(String label) => find.descendant(
  of: find.byType(OpenSetFields),
  matching: find.byWidgetPredicate((w) => w is NumberField && w.label == label),
);

Future<void> _comingWheel(WidgetTester tester) async {
  await _comingOpen(tester);
  final field = tester.getRect(_comingField('Weight'));
  await tester.tapAt(field.centerRight - const Offset(24, 0));
  await tester.pumpAndSettle();
}

Future<void> _comingPick(WidgetTester tester) async {
  await _comingOpen(tester);
  final field = tester.getRect(_comingField('Weight'));
  await tester.tapAt(field.centerLeft + const Offset(30, 0));
  await tester.pumpAndSettle();
}

/// The first set opened to correct, with its small line.
Future<void> _corrected(WidgetTester tester) async {
  await _noRest(tester);
  await tester.pumpAndSettle();
  await _tap(tester, 'Edit set 1');
  await _tap(tester, 'Set 1, change the kind of set');
}

/// Eight sets on a small phone, the last one open.
Future<void> _manySets(WidgetTester tester) async {
  await _noRest(tester);
  final session = _stores(tester).session;
  for (var i = 3; i < 8; i++) {
    await session.addSet(session.current!.exercises[1].id);
  }
  tester.view.physicalSize = const Size(360, 640) * 2;
  await tester.pumpAndSettle();
  await _openRow(tester, 'Set 3');
}

Future<void> _removed(WidgetTester tester) async {
  await _comingOpen(tester);
  await _tap(tester, 'Remove set 3');
  // The note goes by itself, which must not wait in a test.
  addTearDown(() async => tester.pump(const Duration(seconds: 6)));
}

Future<void> _largeText(WidgetTester tester) async {
  tester.platformDispatcher.textScaleFactorTestValue = 2;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  await _comingOpen(tester);
}

const runningScenes = <Scene>[
  Scene(
    'workout-open-coming',
    page: _page,
    variant: _running,
    act: _comingOpen,
  ),
  Scene('workout-open-up', page: _page, variant: _running, act: _upOpen),
  Scene(
    'workout-open-warmup',
    page: _page,
    variant: _running,
    act: _warmUpOpen,
  ),
  Scene(
    'workout-open-wheel',
    page: _page,
    variant: _running,
    act: _comingWheel,
  ),
  Scene('workout-open-pick', page: _page, variant: _running, act: _comingPick),
  Scene(
    'workout-open-corrected',
    page: _page,
    variant: _running,
    act: _corrected,
  ),
  Scene(
    'workout-open-many',
    page: _page,
    variant: _running,
    act: _manySets,
    grows: false,
  ),
  Scene('workout-open-removed', page: _page, variant: _running, act: _removed),
  Scene(
    'workout-open-large-320',
    page: _page,
    variant: _running,
    act: _largeText,
    width: 320,
  ),
  Scene('workout-great-jump', page: _page, variant: _running, act: _greatJump),
  Scene('workout-new-best', page: _page, variant: _running, act: _newBest),
  Scene(
    'workout-rest-new-best',
    page: _page,
    variant: _running,
    act: _restNewBest,
  ),
  Scene(
    'workout-rest-new-best-next',
    page: _page,
    variant: _running,
    act: _restNewBestNext,
  ),
  Scene(
    'workout-rest-new-best-320',
    page: _page,
    variant: _running,
    act: _restNewBest,
    width: 320,
  ),
  Scene('workout', page: _page, variant: _running, act: _noRest),
  Scene('workout-start', page: _page, variant: _running, act: _start),
  Scene('workout-climbs', page: _page, variant: _running, act: _climbing),
  Scene(
    'workout-climbs-320',
    page: _page,
    variant: _running,
    act: _climbing,
    width: 320,
  ),
  Scene('workout-kinds', page: _page, variant: _running, act: _kinds),
  Scene(
    'workout-kinds-320',
    page: _page,
    variant: _running,
    act: _kinds,
    width: 320,
  ),
  Scene('workout-rest', page: _page, variant: _running, act: _rest),
  Scene('workout-rest-away', page: _page, variant: _running, act: _restAway),
  Scene('workout-back-up', page: _page, variant: _running, act: _wayBackUp),
  Scene('workout-back-down', page: _page, variant: _running, act: _wayBackDown),
  Scene(
    'workout-back-320',
    page: _page,
    variant: _running,
    act: _restAway,
    width: 320,
  ),
  Scene(
    'workout-back-large',
    page: _page,
    variant: _running,
    act: _wayBackLarge,
    width: 360,
  ),
  Scene('workout-rows', page: _page, variant: _running, act: _rows),
  Scene(
    'workout-rows-paused',
    page: _page,
    variant: _running,
    act: _rowsPaused,
  ),
  Scene('workout-rows-over', page: _page, variant: _running, act: _rowsOver),
  Scene(
    'workout-rows-large-320',
    page: _page,
    variant: _running,
    act: _rowsLarge,
    width: 320,
  ),
  Scene(
    'workout-cardio-away',
    page: _page,
    variant: _running,
    act: _cardioAway,
  ),
  Scene(
    'workout-cardio-away-320',
    page: _page,
    variant: _running,
    act: _cardioAway,
    width: 320,
  ),
  Scene('workout-weight', page: _page, variant: _running, act: _weight),
  Scene(
    'workout-reps',
    page: _page,
    variant: _running,
    act: _reps,
    // The grid scrolls.
    grows: false,
  ),
  Scene(
    'workout-reps-33',
    page: _page,
    variant: _running,
    act: _repsLate,
    grows: false,
  ),
  Scene('workout-wheel', page: _page, variant: _running, act: _wheel),
  Scene(
    'workout-weight-barbell',
    page: _page,
    variant: _running,
    act: _weightBarbell,
  ),
  Scene(
    'workout-weight-barbell-all',
    page: _page,
    variant: _running,
    act: _weightAllPlates,
  ),
  Scene(
    'workout-weight-barbell-all-320',
    page: _page,
    variant: _running,
    act: _weightAllPlates,
    width: 320,
  ),
  Scene(
    'workout-weight-machine',
    page: _page,
    variant: _running,
    act: _weightMachine,
    // The stack has more plates than any phone is high.
    grows: false,
  ),
  Scene(
    'workout-weight-dumbbell',
    page: _page,
    variant: _running,
    act: _weightDumbbell,
  ),
  Scene(
    'workout-weight-plates',
    page: _page,
    variant: _running,
    act: _weightPlates,
  ),
  Scene(
    'workout-weight-bodyweight',
    page: _page,
    variant: _running,
    act: _weightBodyweight,
  ),
  Scene(
    'workout-different-weights',
    page: _page,
    variant: _running,
    act: _differentWeights,
  ),
  Scene('workout-moving', page: _page, variant: _running, act: _moving),
  Scene('workout--options', page: _page, variant: _running, act: _options),
  Scene(
    'workout--switch',
    page: _page,
    variant: _running,
    act: _switchOut,
    grows: false,
  ),
  Scene('workout--cardio', page: _page, variant: _running, act: _cardio),
];

Future<void> _rest(WidgetTester tester) => _addRowing(_stores(tester));

/// The break of the overhead press, with the next exercise in the window.
Future<void> _restAway(WidgetTester tester) async {
  await _rest(tester);
  final session = _stores(tester).session;
  await session.selectExercise(session.current!.exercises[2].id);
}

/// The way back up from the incline press, without a break.
Future<void> _wayBackUp(WidgetTester tester) async {
  await _noRest(tester);
  final session = _stores(tester).session;
  await session.selectExercise(session.current!.exercises[2].id);
}

/// The way back down from the bench press, which is done.
Future<void> _wayBackDown(WidgetTester tester) async {
  await _noRest(tester);
  final session = _stores(tester).session;
  await session.selectExercise(session.current!.exercises.first.id);
}

Future<void> _wayBackLarge(WidgetTester tester) async {
  tester.platformDispatcher.textScaleFactorTestValue = 2;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  await _restAway(tester);
}

/// The break of the overhead press and a clock of the rowing machine at
/// [seconds], with the incline press in the window.
Future<void> _rows(
  WidgetTester tester, {
  int seconds = 153,
  bool paused = false,
}) async {
  final stores = _stores(tester) as SampleStores;
  await _addRowing(stores);
  final session = stores.session;
  final exercises = session.current!.exercises;
  // The clock of the scenes stands, so it starts with its time.
  stores.data.clocks[exercises.last.id] = CardioClock(
    exerciseId: exercises.last.id,
    elapsed: Duration(seconds: seconds),
    runningSince: paused ? null : stores.data.now(),
  );
  await session.selectExercise(exercises[2].id);
}

Future<void> _rowsPaused(WidgetTester tester) => _rows(tester, paused: true);

Future<void> _rowsOver(WidgetTester tester) => _rows(tester, seconds: 690);

Future<void> _rowsLarge(WidgetTester tester) async {
  tester.platformDispatcher.textScaleFactorTestValue = 2;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  await _rows(tester);
}

/// The rowing machine runs, with the exercise before it in the window.
Future<void> _cardioAway(WidgetTester tester) async {
  await _cardio(tester);
  final session = _stores(tester).session;
  final exercises = session.current!.exercises;
  await session.startCardio(exercises.last.id);
  await session.selectExercise(exercises[exercises.length - 2].id);
}
