import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/app/app_scope.dart';
import 'package:zenith/dev/sample_session_store.dart';
import 'package:zenith/features/plan/plan_page.dart';
import 'package:zenith/features/progress/workout_progress_page.dart';

import '../../helpers/gold.dart';
import '../scene.dart';

Widget _pushDay() => const WorkoutProgressPage(planId: 'push-day');

Widget _plan() => const PlanPage(planId: 'push-day');

/// An earlier time, chosen on the bars.
Future<void> _picked(WidgetTester tester) async {
  final bars = find.bySemanticsLabel('Every time');
  final box = tester.getRect(bars);
  await tester.tapAt(Offset(box.left + box.width * 0.6, box.center.dy));
  await tester.pumpAndSettle();
}

Future<void> _fiftieth(WidgetTester tester) async {
  final stores = AppScope.of(tester.element(find.byType(WorkoutProgressPage)));
  pushDayTimes((stores.session as SampleSessionStore).data, 50);
  await tester.pumpAndSettle();
}

const progressScenes = <Scene>[
  Scene('workout-progress--50th', page: _pushDay, act: _fiftieth),
  Scene('workout-progress', page: _pushDay),
  Scene('workout-progress--picked', page: _pushDay, act: _picked),
  Scene('workout-progress--narrow', page: _pushDay, width: 320),
  Scene('plan--progress', page: _plan),
];
