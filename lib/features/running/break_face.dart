import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../domain/session.dart';
import '../../domain/wording.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/controls.dart';
import '../../ui/press.dart';
import 'card_face.dart';
import 'card_sizes.dart';
import 'face_context.dart';
import 'running_controller.dart';
import 'second_ticker.dart';

/// Between two sets the card is small: the time, what comes next, "+30 s" and
/// "Skip". No set can be logged.
CardFace breakFace(FaceContext face, SessionExercise exercise, RestTimer rest) {
  final sizes = face.sizes;
  return CardFace(
    head: cardTopPad + sizes.title(exercise.exercise.name),
    body: sizes.clock,
    foot: sizes.button + 30,
    title: CardTitle(
      name: exercise.exercise.name,
      onOptions: () => face.onOptions(exercise.id),
    ),
    button: BreakButtons(controller: face.controller),
    content: Padding(
      padding: const EdgeInsets.symmetric(horizontal: cardPad),
      child: Row(
        spacing: 12,
        children: [
          Expanded(
            child: RestClock(rest: rest, controller: face.controller),
          ),
          if (face.controller.activeSet(exercise) case final set?)
            _Next(face: face, exercise: exercise, set: set),
        ],
      ),
    ),
  );
}

/// The large time of the rest. Only this is rebuilt each second.
class RestClock extends StatelessWidget {
  const RestClock({required this.rest, required this.controller, super.key});
  final RestTimer rest;
  final RunningController controller;

  @override
  Widget build(BuildContext context) => SecondTicker(
    anchor: rest.endsAt,
    now: controller.stores.now,
    builder: (context) {
      final left = rest.endsAt.difference(controller.stores.now());
      final seconds = (left.inMicroseconds / Duration.microsecondsPerSecond)
          .ceil();
      final text = clockText(Duration(seconds: seconds < 0 ? 0 : seconds));
      // The countdown is not announced each second (AX4).
      return Semantics(
        label: 'Rest',
        value: text,
        excludeSemantics: true,
        child: SizedBox(
          height: 72,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: SizedBox(
              height: 72,
              child: FittedBox(
                child: Text(
                  text,
                  textScaler: TextScaler.noScaling,
                  style: ZText.number.copyWith(
                    color: context.z.onNight,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}

/// The set that comes next. A tap changes its weight ahead.
class _Next extends StatelessWidget {
  const _Next({required this.face, required this.exercise, required this.set});
  final FaceContext face;
  final SessionExercise exercise;
  final SessionSet set;

  @override
  Widget build(BuildContext context) {
    final number = exercise.sets.indexOf(set) + 1;
    final place = 'Set $number of ${exercise.sets.length}';
    return ListenableBuilder(
      listenable: face.controller.drafts,
      builder: (context, _) {
        final text = setText(
          face.controller.entryOf(set),
          face.controller.unit,
        );
        final color = context.z.onNight;
        return ZTap(
          label: 'Change the next set',
          value: '$place, $text',
          onDark: true,
          corner: ZSize.iconCorner,
          onTap: () => face.onPick(
            ValuePick(
              exerciseId: exercise.id,
              setId: set.id,
              kind: ValueKind.weight,
            ),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: ZSize.headerButton),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(place, style: ZText.small.copyWith(color: color)),
                  Text(text, style: ZText.label.copyWith(color: color)),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// "+30 s" and "Skip".
class BreakButtons extends StatelessWidget {
  const BreakButtons({required this.controller, super.key});
  final RunningController controller;

  @override
  Widget build(BuildContext context) => Row(
    spacing: 8,
    children: [
      Expanded(
        child: _GlassButton(
          '+30 s',
          onPressed: () => unawaited(controller.extendRest()),
        ),
      ),
      Expanded(
        child: ZButton(
          'Skip',
          kind: ZButtonKind.second,
          onColor: true,
          onPressed: () => unawaited(controller.skipRest()),
        ),
      ),
    ],
  );
}

/// The quiet button on the orange filling, white that lets it through.
class _GlassButton extends StatelessWidget {
  const _GlassButton(this.label, {required this.onPressed});
  final String label;
  final VoidCallback onPressed;

  static const _corner = ZSize.button / 2;

  @override
  Widget build(BuildContext context) => ZTap(
    label: label,
    onTap: onPressed,
    onDark: true,
    corner: _corner,
    child: Container(
      constraints: const BoxConstraints(minHeight: ZSize.button),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: context.z.onNight.withValues(alpha: 0.16),
        borderRadius: const BorderRadius.all(Radius.circular(_corner)),
      ),
      child: Text(label, style: ZText.label.copyWith(color: context.z.onNight)),
    ),
  );
}
