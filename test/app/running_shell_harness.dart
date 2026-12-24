import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/app/app_shell.dart';
import 'package:zenith/dev/sample_session_store.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/domain/session.dart';
import 'package:zenith/features/running/running_workout_page.dart';
import 'package:zenith/ui/navigation.dart';

import '../helpers/redesign_checks.dart';

/// Sample stores whose clock stands at 18:00.
SampleStores standing([SampleVariant variant = SampleVariant.running]) =>
    SampleStores(variant: variant, now: () => DateTime(2026, 12, 22, 18));

/// Moves the running workout into the past. Without [loggedBefore] no set
/// is left logged.
void age(
  SampleStores stores, {
  required Duration startedBefore,
  Duration? loggedBefore,
  CardioClock? cardio,
}) {
  final data = (stores.session as SampleSessionStore).data;
  final workout = data.running!;
  final now = data.now();
  data
    ..rest = null
    ..clocks.addAll({if (cardio != null) cardio.exerciseId: cardio})
    ..running = RunningWorkout(
      id: workout.id,
      planId: workout.planId,
      name: workout.name,
      style: workout.style,
      color: workout.color,
      startedAt: now.subtract(startedBefore),
      currentExerciseId: workout.currentExerciseId,
      lastLoggedAt: loggedBefore == null ? null : now.subtract(loggedBefore),
      exercises: loggedBefore != null
          ? workout.exercises
          : [
              for (final exercise in workout.exercises)
                SessionExercise(
                  id: exercise.id,
                  exercise: exercise.exercise,
                  restSeconds: exercise.restSeconds,
                  sets: [
                    for (final set in exercise.sets)
                      SessionSet(id: set.id, planned: set.planned),
                  ],
                ),
            ],
    )
    ..changed();
}

Future<SampleStores> pumpShell(
  WidgetTester tester, {
  SampleStores? stores,
  bool calm = false,
  Size size = referenceSize,
}) async {
  final used = stores ?? standing();
  await pumpZ(tester, const AppShell(), stores: used, calm: calm, size: size);
  await tester.pumpAndSettle();
  return used;
}

/// Opens the running workout from its bar.
Future<void> openFromBar(WidgetTester tester) async {
  await tester.tap(find.byType(ZRunningBar));
  await tester.pumpAndSettle();
}

/// How far the running workout is below the top of the screen.
double pageTop(WidgetTester tester) =>
    tester.getTopLeft(find.byType(RunningWorkoutPage)).dy;

/// Android reporting its predictive back gesture.
Future<void> backGesture(
  WidgetTester tester,
  String method, {
  double? progress,
  bool button = false,
}) async {
  await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
    'flutter/backgesture',
    const StandardMethodCodec().encodeMethodCall(
      MethodCall(
        method,
        progress == null
            ? null
            : <String, dynamic>{
                'touchOffset': button ? null : <double>[5, 300],
                'progress': progress,
                'swipeEdge': 0,
              },
      ),
    ),
    (_) {},
  );
  await tester.pump();
}
