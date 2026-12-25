import 'dart:async';

import 'package:logging/logging.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/session.dart';
import '../domain/still_on.dart';
import '../domain/stores.dart';
import '../domain/wording.dart';
import '../theme/zenith_tokens.dart';
import '../ui/controls.dart';
import '../ui/surfaces.dart';
import 'open_workout.dart';
import 'routes.dart';
import 'running_route.dart';

final _logger = Logger('StillTraining');

/// Whether the finish page is on top, where the question has no place.
bool isFinishing(BuildContext context) {
  String? top;
  Navigator.of(context).popUntil((route) {
    top = route.settings.name;
    return true;
  });
  return top == Routes.finishRouteName;
}

/// The sheet "Still training?" over the running workout, and what follows from
/// it. [since] is the start of the quiet time.
Future<void> askStillTraining(
  BuildContext context,
  AppStores stores,
  DateTime since,
) async {
  if (!RunningWorkoutRoute.isOpen) unawaited(Routes.runningWorkout(context));
  final navigator = Navigator.of(context);
  final workout = stores.session.current!;
  final logged = loggedSetCount(workout);
  final last = workout.lastLoggedAt;
  final minutes = logged > 0 && last != null
      ? minutesToLastSet(workout.startedAt, last)
      : null;
  var choice = await _sheet(context, workout, stores.now(), minutes);
  if (choice == OpenWorkoutChoice.discard && logged > 0 && context.mounted) {
    choice =
        await askToDiscardSets(context, logged) ?? OpenWorkoutChoice.resume;
  }
  // Finished on the lock screen meanwhile.
  if (!context.mounted || stores.session.current?.id != workout.id) return;
  var failure = "Couldn't keep the workout going";
  try {
    await stores.session.markAsked(since);
    switch (choice) {
      case null:
        break;
      case OpenWorkoutChoice.resume:
        await stores.session.keepGoing();
      case OpenWorkoutChoice.finish:
        navigator.popUntil((route) => route is RunningWorkoutRoute);
        if (context.mounted) {
          unawaited(Routes.finishWorkout(context, minutes: minutes));
        }
      case OpenWorkoutChoice.discard:
        failure = "Couldn't discard the workout";
        await stores.session.discard();
        // Its page would stay behind empty. What was below it stays.
        navigator
          ..popUntil((route) => route is RunningWorkoutRoute)
          ..pop();
    }
  } catch (error, stackTrace) {
    _logger.severe(failure, error, stackTrace);
    if (context.mounted) showZNote(context, failure);
  }
}

/// Null when it was closed.
Future<OpenWorkoutChoice?> _sheet(
  BuildContext context,
  RunningWorkout workout,
  DateTime now,
  int? minutes,
) => showZSheet<OpenWorkoutChoice>(
  context,
  title: 'Still training?',
  builder: (sheet) {
    Widget button(
      String label,
      OpenWorkoutChoice choice, {
      ZButtonKind kind = ZButtonKind.main,
      bool danger = false,
    }) => ZButton(
      label,
      kind: kind,
      danger: danger,
      onPressed: () => Navigator.of(sheet).pop(choice),
    );
    return sheetButtons([
      Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(
          lastSetSentence(workout.lastLoggedAt, now),
          style: ZText.body.copyWith(color: sheet.z.ink),
        ),
      ),
      if (minutes != null)
        button(
          'Finish with ${countText(minutes, 'minute')}',
          OpenWorkoutChoice.finish,
        ),
      button('Keep going', OpenWorkoutChoice.resume, kind: ZButtonKind.second),
      button(
        'Discard workout',
        OpenWorkoutChoice.discard,
        kind: ZButtonKind.quiet,
        danger: true,
      ),
    ]);
  },
);
