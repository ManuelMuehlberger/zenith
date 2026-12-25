import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/cover_spec.dart';
import '../domain/session.dart';
import '../domain/stores.dart';
import '../domain/wording.dart';
import '../theme/zenith_tokens.dart';
import '../ui/controls.dart';
import '../ui/cover.dart';
import '../ui/surfaces.dart';

/// What to do with the workout that is still open.
enum OpenWorkoutChoice { resume, finish, discard }

/// A workout without a set for longer than this was left open by mistake.
const abandonedAfter = Duration(minutes: 60);

int loggedSetCount(RunningWorkout workout) => workout.exercises
    .expand((exercise) => exercise.sets)
    .where((set) => set.logged != null)
    .length;

/// Null when there is no reason to ask. A running cardio clock is training,
/// even though no set was logged for long.
bool? abandonedWithSets(SessionStore session, DateTime now) {
  final workout = session.current;
  if (workout == null || session.cardio?.runningSince != null) return null;
  final since = workout.lastLoggedAt ?? workout.startedAt;
  if (now.difference(since) <= abandonedAfter) return null;
  return loggedSetCount(workout) > 0;
}

/// Saves what was logged. A workout that was left open ends with its last set,
/// else now.
Future<void> finishOpenWorkout(AppStores stores) async {
  // The end depends on the last set, which may come from the live card.
  await stores.session.catchUp();
  final workout = stores.session.current!;
  final now = stores.now();
  final last = workout.lastLoggedAt;
  final end = last != null && now.difference(last) > abandonedAfter
      ? last
      : now;
  final seconds = end.difference(workout.startedAt).inSeconds;
  await stores.session.finish(
    FinishDetails(minutes: (seconds / 60).ceil().clamp(1, 300)),
  );
  unawaited(HapticFeedback.heavyImpact());
}

/// The sheet shown when another workout is started. Null when it was closed.
Future<OpenWorkoutChoice?> askBeforeStarting(
  BuildContext context,
  RunningWorkout workout,
) => _ask(
  context,
  workout,
  resume: 'Continue ${workout.name}',
  finish: 'Finish and start new',
  discard: 'Discard and start new',
);

/// The sheet shown when the app is opened again long after the last set.
Future<OpenWorkoutChoice?> askAboutAbandoned(
  BuildContext context,
  RunningWorkout workout,
  DateTime now,
) {
  final last = workout.lastLoggedAt ?? workout.startedAt;
  final time = timeOfDayText(last);
  return _ask(
    context,
    workout,
    summary: _Summary(workout: workout, day: dayText(last, now), time: time),
    resume: 'Continue workout',
    finish: 'Finish at $time',
    discard: 'Discard workout',
  );
}

/// Discarding logged sets asks once more, in a sheet that replaces this one.
Future<OpenWorkoutChoice?> _ask(
  BuildContext context,
  RunningWorkout workout, {
  required String resume,
  required String finish,
  required String discard,
  Widget? summary,
}) async {
  final logged = loggedSetCount(workout);
  final choice = await showZSheet<OpenWorkoutChoice>(
    context,
    title: '${workout.name} is still open',
    builder: (sheet) => _buttons([
      ?summary,
      _button(sheet, resume, OpenWorkoutChoice.resume, ZButtonKind.main),
      // Without a logged set there is nothing to save.
      if (logged > 0)
        _button(sheet, finish, OpenWorkoutChoice.finish, ZButtonKind.second),
      _discardButton(sheet, discard),
    ]),
  );
  if (choice != OpenWorkoutChoice.discard || logged == 0) return choice;
  if (!context.mounted) return null;
  return showZSheet<OpenWorkoutChoice>(
    context,
    title: 'Discard ${countText(logged, 'logged set')}?',
    builder: (sheet) => _buttons([
      ZButton('Keep going', onPressed: () => Navigator.of(sheet).pop()),
      _discardButton(sheet, 'Discard workout'),
    ]),
  );
}

Widget _buttons(List<Widget> children) => Column(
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

/// The cover with what was logged and when.
class _Summary extends StatelessWidget {
  const _Summary({
    required this.workout,
    required this.day,
    required this.time,
  });
  final RunningWorkout workout;
  final String day;
  final String time;

  static const double _cover = 72;

  @override
  Widget build(BuildContext context) {
    final sets = workout.exercises.expand((e) => e.sets).length;
    final when = day == 'Today' || day == 'Yesterday' ? day.toLowerCase() : day;
    return Padding(
      // With the gaps of the sheet and the buttons: 12 above, 20 below.
      padding: const EdgeInsets.only(top: 4, bottom: 12),
      child: Row(
        children: [
          WorkoutCover(workout.cover, size: _cover),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${loggedSetCount(workout)} of '
                  '${countText(sets, 'set')} logged',
                  style: ZText.name,
                ),
                Text(
                  'Last set $when at $time',
                  style: ZText.small.copyWith(color: context.z.inkSoft),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
