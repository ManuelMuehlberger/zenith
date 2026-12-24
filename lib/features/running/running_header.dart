import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../domain/cover_spec.dart';
import '../../domain/session.dart';
import '../../domain/stores.dart';
import '../../domain/wording.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/controls.dart';
import '../../ui/cover.dart';
import '../../ui/icons.dart';
import 'second_ticker.dart';

/// Room left and right of the title, which keeps it in the middle.
const _side = 76.0;
const _cover = 40.0;

/// Minimise, the workout with its time, and Finish.
class RunningHeader extends StatelessWidget {
  const RunningHeader({
    required this.workout,
    required this.now,
    required this.onFinish,
    super.key,
  });
  final RunningWorkout workout;
  final Clock now;
  final VoidCallback onFinish;

  @override
  Widget build(BuildContext context) {
    // With large text the picture makes room for the words.
    final large = MediaQuery.textScalerOf(context).scale(10) >= 13;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: ZSize.workoutHeader),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 0, ZSize.margin, 0),
        child: Row(
          children: [
            SizedBox(
              width: large ? ZSize.headerButton : _side,
              child: Align(
                alignment: Alignment.centerLeft,
                child: ZIconButton(
                  ZIcon.minimise,
                  label: 'Minimise workout',
                  onPressed: () => unawaited(Navigator.of(context).maybePop()),
                ),
              ),
            ),
            Expanded(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                spacing: 10,
                children: [
                  if (!large) WorkoutCover(workout.cover, size: _cover),
                  Flexible(child: _title(context)),
                ],
              ),
            ),
            ConstrainedBox(
              constraints: BoxConstraints(minWidth: large ? 0 : _side),
              child: Align(
                alignment: Alignment.centerRight,
                widthFactor: 1,
                heightFactor: 1,
                child: ZSmallButton(
                  'Finish',
                  kind: ZSmallKind.raised,
                  onPressed: onFinish,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _title(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 3,
    children: [
      Semantics(
        header: true,
        child: Text(
          workout.name,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: ZText.label,
        ),
      ),
      SecondTicker(
        anchor: workout.startedAt,
        now: now,
        builder: (context) => Text(
          clockText(now().difference(workout.startedAt)),
          style: ZText.tiny.copyWith(
            color: context.z.inkSoft,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ),
    ],
  );
}
