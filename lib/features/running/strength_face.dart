import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/plan.dart';
import '../../domain/session.dart';
import '../../domain/wording.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/controls.dart';
import 'best_views.dart';
import 'card_face.dart';
import 'card_lines.dart';
import 'card_sizes.dart';
import 'face_context.dart';
import 'set_fields.dart';
import 'set_lines.dart';

/// The name with what is known about the best of the exercise.
CardTitle _title(FaceContext face, SessionExercise exercise, SessionSet? set) {
  final name = exercise.exercise.name;
  final best =
      set != null && face.controller.bestOf(exercise.exercise.id) != null;
  return CardTitle(
    name: name,
    onOptions: () => face.onOptions(exercise.id),
    onOpen: () => face.onOpen(exercise.id),
    below: best
        ? BestLine(controller: face.controller, exercise: exercise, set: set)
        : null,
    beside: best && face.sizes.fitsSmallMedal(name)
        ? BestMedal(controller: face.controller, exercise: exercise, set: set)
        : null,
  );
}

/// The height of the name and what stands with it.
double _titleHeight(FaceContext face, SessionExercise exercise) =>
    face.sizes.title(
      exercise.exercise.name,
      best: face.controller.bestOf(exercise.exercise.id) != null,
    );

/// Logs the open set, or saves the one that is corrected.
ZButton _button(FaceContext face, SessionExercise exercise, SessionSet set) {
  final words = setWords(exercise.kinds, exercise.sets.indexOf(set));
  return ZButton(
    set.logged == null ? 'Log $words' : 'Save $words',
    kind: ZButtonKind.training,
    onPressed: () => face.controller.press(() {
      if (set.logged != null) {
        unawaited(face.controller.save(exercise.id, set));
        return;
      }
      unawaited(HapticFeedback.mediumImpact());
      unawaited(face.controller.log(exercise.id, set.id));
    }),
  );
}

/// The sets of a strength exercise, the active one with its fields.
CardFace setsFace(FaceContext face, SessionExercise exercise) {
  final sizes = face.sizes;
  final set = face.activeSet(exercise);
  final head = cardTopPad + _titleHeight(face, exercise) + 8;
  final foot = set == null ? cardPad : sizes.foot;
  final unit = face.controller.unit;
  final equipment = exercise.exercise.equipment;
  String text(SetEntry entry) => setText(entry, unit, equipment: equipment);
  final goal = set == null
      ? ''
      : goalText(
          set.planned,
          unit,
          reps: set.goalReps,
          top: exercise.topReps,
          equipment: equipment,
        );
  final last = set?.last == null ? null : text(set!.last!);
  // A warm-up or wind-down has one line, whatever it says.
  final normal = set == null || set.kind == SetKind.normal;
  final activeHeight = normal
      ? sizes.activeSet('Goal $goal', _lastLine(last))
      : sizes.activeSet(set.kind.label, null);
  final lineHeight = sizes.setLine(exercise.sets.length);
  final active = set == null ? 0 : exercise.sets.indexOf(set);
  final lines = set == null
      ? const <CardLine>[]
      : cardLines(
          logged: [for (final s in exercise.sets) s.logged != null],
          active: active,
          room: face.unfolded.contains(exercise.id)
              ? double.infinity
              : face.room - head - foot,
          lineHeight: lineHeight,
          activeHeight: activeHeight,
        );
  final at = lines.indexWhere((l) => l is SetLine && l.index == active);
  return CardFace(
    head: head,
    body: set == null ? 0 : activeHeight + (lines.length - 1) * lineHeight,
    foot: foot,
    reveal: at * lineHeight + activeHeight,
    title: _title(face, exercise, set),
    button: set == null ? null : _button(face, exercise, set),
    content: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final line in lines)
          if (line case SetLine(:final index) when index == active)
            SizedBox(
              key: const ValueKey('active'),
              height: activeHeight,
              child: _ActiveSet(
                face: face,
                exercise: exercise,
                set: set!,
                goal: goal,
                last: last,
              ),
            )
          else
            SizedBox(height: lineHeight, child: _line(face, exercise, line)),
      ],
    ),
  );
}

String? _lastLine(String? last) => last == null ? null : 'Last time $last';

/// The number the set at [index] has, or would have as a normal one.
int _normalNumber(List<SetKind> kinds, int index) =>
    kinds.take(index).where((kind) => kind == SetKind.normal).length + 1;

Widget _line(FaceContext face, SessionExercise exercise, CardLine line) {
  void unfold() => face.onUnfold(exercise.id);
  switch (line) {
    case DoneLine(:final count):
      final text = '${countText(count, 'set')} done';
      return SetLineRow(
        text: text,
        label: text,
        strong: true,
        mark: const SetMark(SetMarkKind.done, number: 0),
        onTap: unfold,
      );
    case MoreLine(:final count):
      final text = 'and $count more';
      return SetLineRow(text: text, label: text, onTap: unfold);
    case SetLine(:final index):
      return _setLine(face, exercise, index);
  }
}

Widget _setLine(FaceContext face, SessionExercise exercise, int index) {
  final set = exercise.sets[index];
  final kinds = exercise.kinds;
  final number = setNumber(kinds, index);
  final name = setName(kinds, index);
  final kind = set.kind == SetKind.normal ? null : set.kind.label;
  final unit = face.controller.unit;
  final logged = set.logged;
  final text = setText(
    logged ?? set.planned,
    unit,
    equipment: exercise.exercise.equipment,
  );
  if (logged != null) {
    final jump = face.controller.jump?.setId == set.id
        ? face.controller.jump
        : null;
    return SetLineRow(
      key: ValueKey(set.id),
      text: text,
      label: 'Edit ${name.toLowerCase()}',
      value: text,
      strong: true,
      mark: SetMark(
        SetMarkKind.done,
        number: number,
        set: set.kind,
        gold: jump != null,
      ),
      note: kind ?? (jump == null ? null : jumpText(jump.percent)),
      keepsNote: kind != null,
      onTap: () => face.controller.correct(set),
    );
  }
  // While a set is corrected, the open one leads back to logging.
  final correcting = face.controller.correctingIn(exercise) != null;
  return SetLineRow(
    key: ValueKey(set.id),
    text: text,
    label: '$name, $text',
    mark: SetMark(SetMarkKind.open, number: number, set: set.kind),
    note: kind,
    keepsNote: true,
    onTap: correcting
        ? () => unawaited(face.controller.select(exercise.id))
        : null,
  );
}

class _ActiveSet extends StatelessWidget {
  const _ActiveSet({
    required this.face,
    required this.exercise,
    required this.set,
    required this.goal,
    required this.last,
  });
  final FaceContext face;
  final SessionExercise exercise;
  final SessionSet set;
  final String goal;
  final String? last;

  @override
  Widget build(BuildContext context) {
    final normal = set.kind == SetKind.normal;
    final height = normal
        ? face.sizes.goal('Goal $goal', _lastLine(last))
        : face.sizes.goal(set.kind.label, null);
    // A line as high as the button of its circle has that much more room
    // around its text, which the gap to the fields gives back.
    final tight = height <= ZSize.touch;
    return Padding(
      padding: EdgeInsets.only(bottom: tight ? 8 : 0),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: tight ? 2 : 10,
        children: [
          SizedBox(height: height, child: _goal()),
          SetFields(face: face, exercise: exercise, set: set),
        ],
      ),
    );
  }

  Widget _goal() {
    final index = exercise.sets.indexOf(set);
    return Padding(
      padding: const EdgeInsets.only(left: GoalLine.inset, right: cardPad),
      child: GoalLine(
        kind: set.kind,
        number: _normalNumber(exercise.kinds, index),
        name: setName(exercise.kinds, index),
        goal: goal,
        last: last,
        stacked: face.sizes.stacksGoal('Goal $goal', _lastLine(last)),
        onKind: (kind) =>
            unawaited(face.controller.setKind(exercise.id, set.id, kind)),
      ),
    );
  }
}

/// While a sheet is open: the name and the fields, so that the card and the
/// sheet both fit. Nothing else can be used then.
CardFace pickFace(FaceContext face, SessionExercise exercise, SessionSet set) {
  return CardFace(
    head: cardTopPad + _titleHeight(face, exercise) + 14,
    body: smallFieldHeight,
    foot: cardPad,
    title: _title(face, exercise, set),
    content: SetFields(
      face: face,
      exercise: exercise,
      set: set,
      height: smallFieldHeight,
    ),
  );
}

/// The card of a workout without exercises.
CardFace emptyFace(FaceContext face, {required VoidCallback onAdd}) =>
    _plainFace(face, 'No exercises yet', 'Add exercise', onAdd);

/// The card after the last exercise.
CardFace allDoneFace(FaceContext face, {required VoidCallback onFinish}) =>
    _plainFace(face, 'All sets done', 'Finish workout', onFinish);

CardFace _plainFace(
  FaceContext face,
  String text,
  String button,
  VoidCallback onPressed,
) {
  final height = face.sizes.allDone(text);
  return CardFace(
    head: 0,
    body: height - face.sizes.foot,
    foot: face.sizes.foot,
    title: const SizedBox.shrink(),
    button: ZButton(
      button,
      kind: ZButtonKind.training,
      onPressed: () => face.controller.press(onPressed),
    ),
    content: Builder(
      builder: (context) => Padding(
        padding: const EdgeInsets.fromLTRB(cardPad, 44, cardPad, 0),
        child: Text(
          text,
          style: ZText.title.copyWith(color: context.z.onNight),
        ),
      ),
    ),
  );
}
