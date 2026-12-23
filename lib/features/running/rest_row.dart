import 'package:material_ui/material_ui.dart';

import '../../domain/session.dart';
import '../../domain/wording.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/controls.dart';
import '../../ui/training.dart';
import 'running_controller.dart';
import 'second_ticker.dart';

/// The rest between the logged and the next set. It counts down, shows "Go"
/// and is gone when the store drops it.
class RestRow extends StatelessWidget {
  const RestRow({required this.rest, required this.controller, super.key});
  final RestTimer rest;
  final RunningController controller;

  @override
  Widget build(BuildContext context) => SecondTicker(
    anchor: rest.endsAt,
    now: controller.stores.now,
    builder: _row,
  );

  Widget _row(BuildContext context) {
    final timer = controller.session.rest;
    if (timer == null) return const SizedBox.shrink();
    final left = timer.endsAt.difference(controller.stores.now());
    final seconds = (left.inMicroseconds / Duration.microsecondsPerSecond)
        .ceil();
    final over = seconds <= 0;
    return ExerciseRail(
      mark: RailMark.none,
      onDark: true,
      restShare: _share(timer, left),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 60),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(0, 8, 20, 8),
          child: Row(
            children: [
              Expanded(
                // Only the end is announced, not every second (AX4).
                child: Semantics(
                  liveRegion: over,
                  label: over ? 'Rest is over' : 'Rest',
                  child: Text(
                    over ? 'Go' : clockText(Duration(seconds: seconds)),
                    style: ZText.heading.copyWith(
                      color: context.z.accent,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ),
              ZSmallButton(
                '+30 s',
                kind: ZSmallKind.quiet,
                onDark: true,
                onPressed: controller.extendRest,
              ),
              ZSmallButton(
                'Skip',
                onDark: true,
                onPressed: controller.skipRest,
              ),
            ],
          ),
        ),
      ),
    );
  }

  double _share(RestTimer timer, Duration left) {
    final whole = timer.endsAt.difference(timer.startedAt).inMicroseconds;
    return whole <= 0 ? 0 : (left.inMicroseconds / whole).clamp(0, 1);
  }
}
