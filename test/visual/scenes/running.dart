import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/app/app_scope.dart';
import 'package:zenith/dev/sample_stores.dart';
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

Future<void> _weight(WidgetTester tester) async {
  await _noRest(tester);
  await tester.pumpAndSettle();
  await _tap(tester, 'Weight');
}

Future<void> _options(WidgetTester tester) async {
  await _noRest(tester);
  await tester.pumpAndSettle();
  await _tap(tester, 'Exercise options');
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

const runningScenes = <Scene>[
  Scene('workout', page: _page, variant: _running, act: _noRest),
  Scene('workout-start', page: _page, variant: _running, act: _start),
  Scene('workout-rest', page: _page, variant: _running, act: _rest),
  Scene('workout-weight', page: _page, variant: _running, act: _weight),
  Scene(
    'workout-different-weights',
    page: _page,
    variant: _running,
    act: _differentWeights,
  ),
  Scene('workout-moving', page: _page, variant: _running, act: _moving),
  Scene('workout--options', page: _page, variant: _running, act: _options),
  Scene('workout--cardio', page: _page, variant: _running, act: _cardio),
];

Future<void> _rest(WidgetTester tester) => _addRowing(_stores(tester));
