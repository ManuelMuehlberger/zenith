import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../domain/plan.dart';
import '../../domain/session.dart';
import '../../domain/wording.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/controls.dart';
import '../../ui/haptics.dart';
import '../../ui/icons.dart';
import 'best_views.dart';
import 'card_face.dart';
import 'card_lines.dart';
import 'card_sizes.dart';
import 'face_context.dart';
import 'open_set.dart';
import 'running_controller.dart';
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
double _titleHeight(
  CardSizes sizes,
  RunningController controller,
  SessionExercise exercise,
) => sizes.title(
  exercise.exercise.name,
  best: controller.bestOf(exercise.exercise.id) != null,
);

double _headHeight(
  CardSizes sizes,
  RunningController controller,
  SessionExercise exercise,
) => cardTopPad + _titleHeight(sizes, controller, exercise) + 8;

/// The height of the card that shows the name, the open set and the button.
// policy: allow-public-api what the large cover has to leave free
double leastSetsCard(
  CardSizes sizes,
  RunningController controller,
  SessionExercise exercise,
) {
  if (exercise.sets.isEmpty) return 0;
  final head = _headHeight(sizes, controller, exercise);
  final set = controller.activeSet(exercise);
  if (set == null) {
    return head + sizes.setLine(exercise.sets.length) + cardPad;
  }
  final (goal, last) = _goalOf(controller, exercise, set);
  return head + _activeHeight(sizes, set, goal, last) + sizes.foot;
}

/// A warm-up or wind-down has one line, whatever it says.
double _activeHeight(
  CardSizes sizes,
  SessionSet set,
  String goal,
  String? last,
) => set.kind == SetKind.normal
    ? sizes.activeSet('Goal $goal', _lastLine(last))
    : sizes.activeSet(set.kind.label, null);

/// Logs the open set, or saves the one that is corrected.
ZButton _button(FaceContext face, SessionExercise exercise, SessionSet set) {
  final words = setWords(exercise.kinds, exercise.sets.indexOf(set));
  void press() {
    if (set.logged != null) {
      unawaited(face.controller.save(exercise.id, set));
      return;
    }
    unawaited(Haptics.mediumImpact());
    unawaited(face.controller.log(exercise.id, set.id));
  }

  return ZButton(
    set.logged == null ? 'Log $words' : 'Save $words',
    kind: ZButtonKind.training,
    onDark: true,
    onPressed: set.logged != null || face.controller.canLog(exercise.id)
        ? () => face.controller.press(press)
        : null,
  );
}

/// The sets of a strength exercise, the active one with its fields.
CardFace setsFace(FaceContext face, SessionExercise exercise) {
  final sizes = face.sizes;
  final set = face.controller.activeSet(exercise);
  final head = _headHeight(sizes, face.controller, exercise);
  final button = set != null && face.needsButton(set)
      ? _button(face, exercise, set)
      : null;
  final foot = button == null ? cardPad : sizes.foot;
  final list = exercise.sets.isEmpty
      ? null
      : _listOf(face, exercise, set, head + foot);
  return CardFace(
    head: head,
    body: list?.height ?? 0,
    foot: foot,
    reveal: list?.reveal ?? 0,
    least: list == null ? 0 : head + list.active + foot,
    title: _title(face, exercise, set ?? exercise.sets.lastOrNull),
    button: button,
    content: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: list?.rows ?? const [],
    ),
  );
}

/// The rows of the sets, their height, and how far down the active set or the
/// open one ends.
typedef _SetList = ({
  List<Widget> rows,
  double height,
  double reveal,

  /// The height of the active set.
  double active,
});

_SetList _listOf(
  FaceContext face,
  SessionExercise exercise,
  SessionSet? set,
  double around,
) {
  final sizes = face.sizes;
  final lineHeight = sizes.setLine(exercise.sets.length);
  final bin = exercise.sets.length > 1;
  // Without a set that is up, all rows are as high as each other.
  final activeHeight = set == null
      ? lineHeight
      : set.logged != null
      ? lineHeight + _correctedExtra(sizes.kinds(bin: bin))
      : _upHeight(face, exercise, set);
  final active = set == null ? -1 : exercise.sets.indexOf(set);
  final open = exercise.sets.indexWhere((s) => s.id == face.open);
  // What the open row or the small line of the active set adds.
  final kinds = open < 0 ? 0.0 : sizes.kinds(bin: bin);
  final extra = open < 0
      ? 0.0
      : open == active
      ? kinds + openSetPad
      : OpenSetFields.height(kinds);
  final room = face.unfolded.contains(exercise.id)
      ? double.infinity
      : face.room - around;
  // Adding gives way to the sets, open or not: the options have it too.
  final whole = activeHeight + exercise.sets.length * lineHeight;
  final add = whole <= room ? lineHeight : 0.0;
  final lines = cardLines(
    logged: [for (final s in exercise.sets) s.logged != null],
    active: active,
    open: open < 0 ? null : open,
    room: room - extra - add,
    lineHeight: lineHeight,
    activeHeight: activeHeight,
  );
  int at(int index) =>
      lines.indexWhere((l) => l is SetLine && l.index == index);
  final shown = at(open < 0 ? active : open);
  final below = shown >= at(active) ? activeHeight - lineHeight : 0.0;
  return (
    height: activeHeight + (lines.length - 1) * lineHeight + extra + add,
    reveal: (shown + 1) * lineHeight + below + extra,
    active: activeHeight,
    rows: [
      for (final line in lines) ...[
        if (line case SetLine(:final index) when index == active)
          SizedBox(
            key: const ValueKey('active'),
            height: activeHeight,
            child: set!.logged != null
                ? _corrected(face, exercise, set, lineHeight)
                : _up(face, exercise, set),
          )
        else
          SizedBox(height: lineHeight, child: _line(face, exercise, line)),
        if (line case SetLine(:final index) when index == open)
          _opened(face, exercise, exercise.sets[index], extra),
      ],
      if (add > 0) SizedBox(height: add, child: _addLine(face, exercise)),
    ],
  );
}

double _upHeight(FaceContext face, SessionExercise exercise, SessionSet set) {
  final (goal, last) = _goalOf(face.controller, exercise, set);
  return _activeHeight(face.sizes, set, goal, last);
}

Widget _up(FaceContext face, SessionExercise exercise, SessionSet set) {
  final (goal, last) = _goalOf(face.controller, exercise, set);
  return _ActiveSet(
    face: face,
    exercise: exercise,
    set: set,
    goal: goal,
    last: last,
  );
}

/// What a corrected set has below its row: the fields and the small line.
double _correctedExtra(double kinds) =>
    openSetGap + fieldHeight + openSetGap + kinds + openSetPad;

Widget _corrected(
  FaceContext face,
  SessionExercise exercise,
  SessionSet set,
  double lineHeight,
) => Column(
  crossAxisAlignment: CrossAxisAlignment.stretch,
  children: [
    SizedBox(
      height: lineHeight,
      child: LoggedRow(face: face, exercise: exercise, set: set, open: true),
    ),
    const SizedBox(height: openSetGap),
    SetFields(face: face, exercise: exercise, set: set),
    const SizedBox(height: openSetGap),
    SetKindLine(face: face, exercise: exercise, set: set),
  ],
);

/// What the open [set] shows below its row: a coming one its fields too.
Widget _opened(
  FaceContext face,
  SessionExercise exercise,
  SessionSet set,
  double height,
) => face.controller.activeSet(exercise)?.id == set.id
    ? SizedBox(
        key: const ValueKey('kinds'),
        height: height,
        child: Align(
          alignment: Alignment.topCenter,
          child: SetKindLine(face: face, exercise: exercise, set: set),
        ),
      )
    : SizedBox(
        key: ValueKey('open ${set.id}'),
        height: height,
        child: OpenSetFields(face: face, exercise: exercise, set: set),
      );

/// Adds a set at the end of the list.
Widget _addLine(FaceContext face, SessionExercise exercise) => SetLineRow(
  text: 'Add a set',
  label: 'Add a set',
  strong: true,
  mark: Builder(
    builder: (context) => SizedBox.square(
      dimension: markSize,
      child: Center(
        child: ZGlyph(ZIcon.add, size: 20, color: context.z.onNight),
      ),
    ),
  ),
  onTap: () => face.controller.press(() => face.onAddSet(exercise.id)),
);

/// What "Goal" and "Last time" say of [set].
(String, String?) _goalOf(
  RunningController controller,
  SessionExercise exercise,
  SessionSet set,
) {
  final unit = controller.unit;
  final equipment = exercise.exercise.equipment;
  final goal = goalText(
    set.planned,
    unit,
    reps: set.goalReps,
    top: set.hasOwnReps ? null : exercise.topReps,
    equipment: equipment,
  );
  final last = set.last;
  return (
    goal,
    last == null ? null : setText(last, unit, equipment: equipment),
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
  if (set.logged != null) {
    return LoggedRow(
      key: ValueKey(set.id),
      face: face,
      exercise: exercise,
      set: set,
      open: false,
    );
  }
  final kinds = exercise.kinds;
  final name = setName(kinds, index);
  final kind = set.kind == SetKind.normal ? null : set.kind.label;
  // While a set is corrected, the next one leads back to logging.
  final correcting = face.controller.correctingIn(exercise) != null;
  final next = exercise.sets.where((s) => s.logged == null).first;
  void tap() {
    if (correcting) unawaited(face.controller.select(exercise.id));
    if (!correcting || set.id != next.id) face.onToggle(exercise, set);
  }

  return ListenableBuilder(
    key: ValueKey(set.id),
    listenable: face.controller.drafts,
    builder: (context, _) {
      final text = setText(
        face.controller.entryOf(set),
        face.controller.unit,
        equipment: exercise.exercise.equipment,
      );
      return SetLineRow(
        text: text,
        label: '$name, $text',
        mark: SetMark(
          SetMarkKind.open,
          number: setNumber(kinds, index),
          set: set.kind,
        ),
        note: kind,
        keepsNote: true,
        open: face.open == set.id,
        onTap: tap,
      );
    },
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
        open: face.open == set.id,
        onToggle: () => face.onToggle(exercise, set),
      ),
    );
  }
}

/// While a sheet is open: the name and the fields, so that the card and the
/// sheet both fit. Nothing else can be used then.
CardFace pickFace(FaceContext face, SessionExercise exercise, SessionSet set) {
  return CardFace(
    head: cardTopPad + _titleHeight(face.sizes, face.controller, exercise) + 14,
    body: smallFieldHeight,
    foot: cardPad,
    // Only the set that is up says whether it is a new best.
    title: _title(
      face,
      exercise,
      face.controller.activeSet(exercise) ?? exercise.sets.lastOrNull,
    ),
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
