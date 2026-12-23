import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/plan.dart';
import '../../domain/session.dart';
import '../../domain/wording.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/controls.dart';
import '../../ui/icons.dart';
import '../../ui/training.dart';
import 'running_controller.dart';
import 'second_ticker.dart';
import 'step_button.dart';
import 'value_sheets.dart';

const _lowest = 1;
const _highest = 10;

/// The open set of a cardio exercise: clock, level, and what starts and ends
/// it. When every set is logged, the last one, which can still be corrected.
class CardioPanel extends StatelessWidget {
  const CardioPanel({
    required this.controller,
    required this.exercise,
    super.key,
  });
  final RunningController controller;
  final SessionExercise exercise;

  SessionSet? get _set =>
      controller.activeSet(exercise) ?? exercise.sets.lastOrNull;

  @override
  Widget build(BuildContext context) {
    final set = _set;
    if (set == null) return const SizedBox.shrink();
    final clock = controller.session.cardio;
    final own = clock?.exerciseId == exercise.id && set.logged == null
        ? clock
        : null;
    final last = set.last;
    return ExerciseRail(
      mark: RailMark.none,
      onDark: true,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(0, 0, 20, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 24),
              child: Text(
                last == null
                    ? 'First time'
                    : 'Last time ${setText(last, controller.unit)}',
                style: ZText.small.copyWith(color: context.z.onNightSoft),
              ),
            ),
            const SizedBox(height: 10),
            _dial(context, set, own),
            if (exercise.exercise.logsLevel) ...[
              const SizedBox(height: 14),
              ListenableBuilder(
                listenable: controller.drafts,
                builder: (context, _) => _level(context, set),
              ),
            ],
            if (set.logged == null) ...[
              const SizedBox(height: 14),
              _buttons(set, own),
            ],
          ],
        ),
      ),
    );
  }

  Duration _elapsed(SessionSet set, CardioClock? clock) {
    final logged = set.logged;
    if (logged != null) return Duration(seconds: logged.seconds);
    if (clock == null) return Duration.zero;
    final since = clock.runningSince;
    if (since == null) return clock.elapsed;
    return clock.elapsed + controller.stores.now().difference(since);
  }

  /// Without a planned time there is nothing to fill the ticks against.
  Widget _dial(BuildContext context, SessionSet set, CardioClock? clock) {
    final goal = set.planned.seconds;
    final since = clock?.runningSince;
    return SecondTicker(
      anchor: since?.subtract(clock!.elapsed) ?? controller.stores.now(),
      running: since != null,
      now: controller.stores.now,
      builder: (context) {
        final elapsed = _elapsed(set, clock);
        return TickDial(
          share: goal > 0 ? elapsed.inSeconds / goal : 0,
          value: clockText(elapsed),
          caption: goal > 0 ? 'of ${hoursText((goal / 60).round())}' : '',
          onDark: true,
          onTap: () => showTimeSheet(context, controller, exercise.id, set.id),
        );
      },
    );
  }

  void _setLevel(SessionSet set, int level) {
    final entry = controller.cardioEntryOf(exercise, set);
    final next = SetEntry.cardio(seconds: entry.seconds, level: level);
    // A logged set has no button to save it, so it is saved at once.
    if (set.logged != null) {
      controller.save(exercise.id, set, entry: next);
    } else {
      controller.change(set, next);
    }
  }

  Widget _level(BuildContext context, SessionSet set) {
    final level = controller.cardioEntryOf(exercise, set).level;
    Widget button(ZIcon icon, String label, int next) => StepButton(
      icon: icon,
      label: label,
      size: ZSize.headerButton,
      onDark: true,
      onStep: next < _lowest || next > _highest
          ? null
          : () => _setLevel(set, next),
    );
    return Row(
      children: [
        Expanded(
          child: Text(
            'Level',
            style: ZText.name.copyWith(color: context.z.onNight),
          ),
        ),
        button(ZIcon.less, 'Lower level', level - 1),
        ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 60),
          child: Text(
            '$level',
            textAlign: TextAlign.center,
            style: ZText.heading.copyWith(color: context.z.onNight),
          ),
        ),
        button(ZIcon.add, 'Higher level', level + 1),
      ],
    );
  }

  Widget _buttons(SessionSet set, CardioClock? clock) {
    if (clock == null) {
      return ZButton(
        'Start',
        kind: ZButtonKind.training,
        onPressed: () => controller.startCardio(exercise.id),
      );
    }
    final running = clock.runningSince != null;
    return Row(
      spacing: 8,
      children: [
        Expanded(
          child: ZButton(
            running ? 'Pause' : 'Resume',
            kind: ZButtonKind.second,
            onDark: true,
            onPressed: running
                ? controller.pauseCardio
                : () => controller.startCardio(exercise.id),
          ),
        ),
        Expanded(
          child: ZButton(
            'Done',
            kind: ZButtonKind.training,
            onPressed: () => _done(set, clock),
          ),
        ),
      ],
    );
  }

  void _done(SessionSet set, CardioClock clock) {
    HapticFeedback.mediumImpact();
    final seconds = _elapsed(set, clock).inSeconds;
    controller.log(
      exercise.id,
      set.id,
      entry: SetEntry.cardio(
        seconds: seconds < 1 ? 1 : seconds,
        level: controller.cardioEntryOf(exercise, set).level,
      ),
    );
  }
}
