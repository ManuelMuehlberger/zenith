import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/app/app_scope.dart';
import 'package:zenith/dev/sample_library_stores.dart';
import 'package:zenith/dev/sample_session_store.dart';
import 'package:zenith/domain/history.dart';
import 'package:zenith/features/plan/plan_page.dart';
import 'package:zenith/features/progress/workout_progress_page.dart';
import 'package:zenith/ui/charts/scrub.dart';

import '../../helpers/gold.dart';
import '../../helpers/progress_fixtures.dart';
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

Widget _mixed() => const WorkoutProgressPage(planId: 'mixed');

Future<void> Function(WidgetTester) _history(
  List<PastWorkout> times, {
  double? tap,
}) => (tester) async {
  final stores = AppScope.of(tester.element(find.byType(WorkoutProgressPage)));
  final data = (stores.history as SampleHistoryStore).data;
  data.history.clear();
  times.forEach(data.addWorkout);
  tester.element(find.byType(WorkoutProgressPage)).markNeedsBuild();
  await tester.pumpAndSettle();
  if (tap == null) return;
  final box = tester.getRect(find.byType(ChartScrub).first);
  await tester.tapAt(Offset(box.left + box.width * tap, box.center.dy));
  await tester.pumpAndSettle();
};

final progressScenes = <Scene>[
  Scene('workout-progress--pause', page: _mixed, act: _history(benchPause())),
  Scene(
    'workout-progress--paused-time',
    page: _mixed,
    act: _history(benchPause(), tap: .5),
  ),
  Scene(
    'workout-progress--skipped',
    page: _mixed,
    act: _history(
      benchPause(
        instead: {
          pullUp: lifted(10, const [8]),
        },
      ),
    ),
  ),
  Scene('workout-progress--50th', page: _pushDay, act: _fiftieth),
  Scene('workout-progress', page: _pushDay),
  Scene('workout-progress--picked', page: _pushDay, act: _picked),
  Scene('workout-progress--narrow', page: _pushDay, width: 320),
  Scene('plan--progress', page: _plan),
];
