import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../domain/history.dart';
import '../domain/plan.dart';
import '../domain/stores.dart';
import 'app_scope.dart';
import 'open_workout.dart';
import 'routes.dart';

/// A second tap while the first one is still being answered does nothing.
final _starting = Expando<bool>();

/// The only way a screen starts a workout. Asks what to do when another one
/// is running, then opens the running workout. Without [plan] and [repeat] it
/// starts an empty one.
Future<void> startWorkout(
  BuildContext context, {
  WorkoutPlan? plan,
  PastWorkout? repeat,
}) async {
  final stores = AppScope.of(context);
  if (_starting[stores] ?? false) return;
  _starting[stores] = true;
  try {
    if (!await _makeRunning(context, stores, plan: plan, repeat: repeat)) {
      return;
    }
  } finally {
    _starting[stores] = false;
  }
  if (context.mounted) {
    // Also from a workout page: minimising leads to the bar.
    unawaited(Routes.runningWorkout(context, toTabs: true));
  }
}

/// False when the question about the open workout was closed.
Future<bool> _makeRunning(
  BuildContext context,
  AppStores stores, {
  required WorkoutPlan? plan,
  required PastWorkout? repeat,
}) async {
  if (stores.session.current case final open?) {
    // Starting what is already running continues it.
    if (repeat == null && open.planId == plan?.id) return true;

    // Whether it has something to save depends on the live card, too.
    await stores.session.catchUp();
    if (!context.mounted) return false;
    final choice = await askBeforeStarting(
      context,
      stores.session.current ?? open,
    );
    switch (choice) {
      case null:
        return false;
      case OpenWorkoutChoice.resume:
        return true;
      case OpenWorkoutChoice.finish:
        await finishOpenWorkout(stores);
      case OpenWorkoutChoice.discard:
        await stores.session.discard();
    }
  }
  await _start(stores.session, plan, repeat);
  return true;
}

Future<void> _start(
  SessionStore session,
  WorkoutPlan? plan,
  PastWorkout? repeat,
) {
  if (plan != null) return session.start(plan);
  if (repeat != null) return session.repeat(repeat);
  return session.startEmpty();
}
