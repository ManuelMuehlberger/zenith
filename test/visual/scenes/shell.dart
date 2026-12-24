import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/app/app_scope.dart';
import 'package:zenith/app/app_shell.dart';
import 'package:zenith/dev/sample_session_store.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/domain/session.dart';

import '../scene.dart';

const _running = SampleVariant.running;

SampleSessionStore _session(WidgetTester tester) =>
    AppScope.of(tester.element(find.byType(AppShell))).session
        as SampleSessionStore;

/// The rest ended a moment ago.
Future<void> _restOver(WidgetTester tester) async {
  final data = _session(tester).data;
  data
    ..rest = RestTimer(
      startedAt: data.now().subtract(const Duration(seconds: 122)),
      endsAt: data.now().subtract(const Duration(seconds: 2)),
    )
    ..changed();
}

Future<void> _openTab(WidgetTester tester, String tab) =>
    tester.tap(find.text(tab).last);

Future<void> _workouts(WidgetTester tester) => _openTab(tester, 'Workouts');
Future<void> _insights(WidgetTester tester) => _openTab(tester, 'Insights');

/// The app is opened again at 18:00, the last set was at 14:20.
Future<void> _resume(WidgetTester tester) async {
  final data = _session(tester).data;
  final workout = data.running!;
  final now = data.now();
  data
    ..rest = null
    ..running = RunningWorkout(
      id: workout.id,
      planId: workout.planId,
      name: workout.name,
      style: workout.style,
      color: workout.color,
      startedAt: DateTime(now.year, now.month, now.day, 14),
      exercises: workout.exercises,
      currentExerciseId: workout.currentExerciseId,
      lastLoggedAt: DateTime(now.year, now.month, now.day, 14, 20),
    )
    ..changed();
  tester.binding
    ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
    ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
}

const shellScenes = <Scene>[
  Scene('running-home', variant: _running),
  Scene('running-home-rest-over', variant: _running, act: _restOver),
  Scene('running-workouts', variant: _running, act: _workouts),
  Scene('running-insights', variant: _running, act: _insights),
  Scene('running-resume', variant: _running, act: _resume),
];
