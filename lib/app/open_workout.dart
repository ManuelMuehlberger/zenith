import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/session.dart';
import '../domain/still_on.dart';
import '../domain/stores.dart';
import '../domain/wording.dart';
import '../ui/controls.dart';
import '../ui/surfaces.dart';

/// What to do with the workout that is still open.
enum OpenWorkoutChoice { resume, finish, discard }

int loggedSetCount(RunningWorkout workout) => workout.exercises
    .expand((exercise) => exercise.sets)
    .where((set) => set.logged != null)
    .length;

/// Saves what was logged. A workout that was left open ends with its last set,
/// else now.
Future<void> finishOpenWorkout(AppStores stores) async {
  // The end depends on the last set, which may come from the live card.
  await stores.session.catchUp();
  final workout = stores.session.current!;
  final now = stores.now();
  final last = workout.lastLoggedAt;
  final end = last != null && now.difference(last) > quietLimit ? last : now;
  final seconds = end.difference(workout.startedAt).inSeconds;
  await stores.session.finish(
    FinishDetails(minutes: (seconds / 60).ceil().clamp(1, 300)),
  );
  unawaited(HapticFeedback.heavyImpact());
}

/// The sheet shown when another workout is started. Null when it was closed.
/// Discarding logged sets asks once more, in a sheet that replaces this one.
Future<OpenWorkoutChoice?> askBeforeStarting(
  BuildContext context,
  RunningWorkout workout,
) async {
  final logged = loggedSetCount(workout);
  final choice = await showZSheet<OpenWorkoutChoice>(
    context,
    title: '${workout.name} is still open',
    builder: (sheet) => sheetButtons([
      _button(
        sheet,
        'Continue ${workout.name}',
        OpenWorkoutChoice.resume,
        ZButtonKind.main,
      ),
      // Without a logged set there is nothing to save.
      if (logged > 0)
        _button(
          sheet,
          'Finish and start new',
          OpenWorkoutChoice.finish,
          ZButtonKind.second,
        ),
      _discardButton(sheet, 'Discard and start new'),
    ]),
  );
  if (choice != OpenWorkoutChoice.discard || logged == 0) return choice;
  if (!context.mounted) return null;
  return askToDiscardSets(context, logged);
}

/// [OpenWorkoutChoice.discard], or null for "Keep going".
Future<OpenWorkoutChoice?> askToDiscardSets(BuildContext context, int logged) =>
    showZSheet<OpenWorkoutChoice>(
      context,
      title: 'Discard ${countText(logged, 'logged set')}?',
      builder: (sheet) => sheetButtons([
        ZButton('Keep going', onPressed: () => Navigator.of(sheet).pop()),
        _discardButton(sheet, 'Discard workout'),
      ]),
    );

Widget sheetButtons(List<Widget> children) => Column(
  crossAxisAlignment: CrossAxisAlignment.stretch,
  spacing: 8,
  children: children,
);

Widget _button(
  BuildContext sheet,
  String label,
  OpenWorkoutChoice choice,
  ZButtonKind kind,
) => ZButton(
  label,
  kind: kind,
  onPressed: () => Navigator.of(sheet).pop(choice),
);

/// Discarding looks the same in every sheet (BT9).
Widget _discardButton(BuildContext sheet, String label) => ZButton(
  label,
  kind: ZButtonKind.quiet,
  danger: true,
  onPressed: () => Navigator.of(sheet).pop(OpenWorkoutChoice.discard),
);
