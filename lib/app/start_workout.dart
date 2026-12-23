import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../domain/history.dart';
import '../domain/plan.dart';
import 'app_scope.dart';
import 'routes.dart';

/// The only way a screen starts a workout. Asks what to do when another one
/// is running, then opens the running workout. Without [plan] and [repeat] it
/// starts an empty one.
///
/// Shell until S15: a running workout is opened as it is, without asking.
Future<void> startWorkout(
  BuildContext context, {
  WorkoutPlan? plan,
  PastWorkout? repeat,
}) async {
  final session = AppScope.of(context).session;
  if (session.current == null) {
    if (plan != null) {
      await session.start(plan);
    } else if (repeat != null) {
      await session.repeat(repeat);
    } else {
      await session.startEmpty();
    }
  }
  if (context.mounted) unawaited(Routes.runningWorkout(context));
}
