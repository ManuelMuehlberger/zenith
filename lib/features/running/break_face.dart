import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../domain/session.dart';
import '../../domain/set_kind.dart';
import '../../domain/wording.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/press.dart';
import '../../ui/second_ticker.dart';
import 'best_views.dart';
import 'card_face.dart';
import 'card_sizes.dart';
import 'face_context.dart';
import 'running_controller.dart';

/// Between two sets the card is small: the time, what comes next, "+30 s" and
/// "Skip". No set of this exercise can be logged.
CardFace breakFace(FaceContext face, SessionExercise exercise, RestTimer rest) {
  final sizes = face.sizes;
  final head = cardTopPad + sizes.title(exercise.exercise.name);
  final foot = sizes.button + 30;
  final best = face.best;
  final words = best == null
      ? null
      : BestWords.of(best, exercise.id, face.controller);
  final part = words == null
      ? null
      : sizes.medalPart(
          words.lines,
          whole: words.set,
          room: face.room - head - _timeGap - sizes.clock - foot,
        );
  final above = part == null ? 0.0 : part.height + _timeGap;
  return CardFace(
    head: head,
    body: above + sizes.clock,
    foot: foot,
    fill: part == null ? null : _timeGap + sizes.clock + foot,
    title: CardTitle(
      name: exercise.exercise.name,
      onOptions: () => face.onOptions(exercise.id),
      onOpen: () => face.onOpen(exercise.id),
    ),
    button: _BreakButtons(controller: face.controller),
    content: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (part != null) ...[
          SizedBox(
            height: part.height,
            child: BreakMedal(best: best!, words: words!, size: part.size),
          ),
          const SizedBox(height: _timeGap),
        ],
        SizedBox(
          height: sizes.clock,
          child: _TimeRow(face: face, exercise: exercise, rest: rest),
        ),
      ],
    ),
  );
}

/// Between the medal and the filling with the time.
const _timeGap = 12.0;

/// The time, with what comes next beside it.
class _TimeRow extends StatelessWidget {
  const _TimeRow({
    required this.face,
    required this.exercise,
    required this.rest,
  });
  final FaceContext face;
  final SessionExercise exercise;
  final RestTimer rest;

  @override
  Widget build(BuildContext context) => Padding(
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
  );
}

/// The time of the rest: large on the card, [small] in the row of its exercise
/// while another one is in the window. Only this is rebuilt each second.
class RestClock extends StatelessWidget {
  const RestClock({
    required this.rest,
    required this.controller,
    this.small = false,
    super.key,
  });
  final RestTimer rest;
  final RunningController controller;
  final bool small;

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
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            text,
            textScaler: TextScaler.noScaling,
            style: (small ? ZText.smallStrong : ZText.clock).copyWith(
              color: small ? context.z.onAccent : context.z.onNight,
              fontFeatures: const [FontFeature.tabularFigures()],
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
    final place = setPlace(exercise.kinds, exercise.sets.indexOf(set));
    return ListenableBuilder(
      listenable: face.controller.drafts,
      builder: (context, _) {
        final text = setText(
          face.controller.entryOf(set),
          face.controller.unit,
          equipment: exercise.exercise.equipment,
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
class _BreakButtons extends StatelessWidget {
  const _BreakButtons({required this.controller});
  final RunningController controller;

  @override
  Widget build(BuildContext context) {
    final z = context.z;
    return Row(
      spacing: 8,
      children: [
        Expanded(
          child: _RestButton(
            '+30 s',
            // White that lets the filling through.
            color: z.onNight.withValues(alpha: 0.16),
            ink: z.onNight,
            onPressed: () =>
                controller.press(() => unawaited(controller.extendRest())),
          ),
        ),
        Expanded(
          child: _RestButton(
            'Skip',
            color: z.paper,
            ink: z.onPaper,
            onPressed: () =>
                controller.press(() => unawaited(controller.skipRest())),
          ),
        ),
      ],
    );
  }
}

/// A button on the orange filling.
class _RestButton extends StatelessWidget {
  const _RestButton(
    this.label, {
    required this.color,
    required this.ink,
    required this.onPressed,
  });
  final String label;
  final Color color;
  final Color ink;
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
        color: color,
        borderRadius: const BorderRadius.all(Radius.circular(_corner)),
      ),
      child: Text(label, style: ZText.label.copyWith(color: ink)),
    ),
  );
}
