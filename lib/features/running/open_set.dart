import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../domain/session.dart';
import '../../domain/set_kind.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/controls.dart';
import 'card_sizes.dart';
import 'face_context.dart';
import 'set_fields.dart';

/// Between the edge of the card and the ground of an open coming set.
const _panelEdge = 8.0;

/// The small line below the fields of a set: its kinds, and the bin unless it
/// is the only set.
// policy: allow-public-api the set that is up and an open coming one
class SetKindLine extends StatelessWidget {
  const SetKindLine({
    required this.face,
    required this.exercise,
    required this.set,
    super.key,
  });
  final FaceContext face;
  final SessionExercise exercise;
  final SessionSet set;

  @override
  Widget build(BuildContext context) {
    final controller = face.controller;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: cardPad),
      // They take the place of what was just logged, so they wait as the
      // buttons do.
      child: ZSetKinds(
        kind: set.kind,
        name: setName(exercise.kinds, exercise.sets.indexOf(set)),
        onDark: true,
        onChanged: (kind) => controller.press(
          () => unawaited(controller.setKind(exercise.id, set.id, kind)),
        ),
        onRemove: exercise.sets.length == 1
            ? null
            : () => controller.press(() => face.onRemove(exercise.id, set.id)),
      ),
    );
  }
}

/// The fields and the small line of an open coming set, below its row, on a
/// ground of their own.
// policy: allow-public-api part of the card of the running workout
class OpenSetFields extends StatelessWidget {
  const OpenSetFields({
    required this.face,
    required this.exercise,
    required this.set,
    super.key,
  });
  final FaceContext face;
  final SessionExercise exercise;
  final SessionSet set;

  /// The height this needs with a small line of [kinds].
  static double height(double kinds) =>
      openSetPad + fieldHeight + openSetGap + kinds + openSetPad;

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      Positioned.fill(
        left: _panelEdge,
        right: _panelEdge,
        bottom: openSetPad / 2,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: context.z.trainingRaised,
            borderRadius: const BorderRadius.all(
              Radius.circular(ZSize.cardCorner),
            ),
          ),
        ),
      ),
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: openSetPad),
          SetFields(face: face, exercise: exercise, set: set),
          const SizedBox(height: openSetGap),
          SetKindLine(face: face, exercise: exercise, set: set),
        ],
      ),
    ],
  );
}
