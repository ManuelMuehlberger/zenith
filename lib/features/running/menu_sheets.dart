import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../domain/exercise.dart';
import '../../domain/session.dart';
import '../../domain/set_kind.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/icons.dart';
import '../../ui/surfaces.dart';
import 'running_controller.dart';

typedef _Action = ({ZIcon icon, String text, bool danger, VoidCallback onTap});

Set<String> _inWorkout(RunningController controller) => {
  for (final e in controller.workout?.exercises ?? const []) e.exercise.id,
};

/// Do later, switch out, the sets, remove from today. Changes here never change
/// the plan.
void showOptionsSheet(
  BuildContext page,
  RunningController controller,
  String exerciseId,
) {
  final exercise = controller.exercise(exerciseId)?.exercise;
  if (exercise == null) return;
  final cardio = exercise.kind == ExerciseKind.cardio;
  final next = _after(controller, exerciseId);
  _showActions(page, exercise.name, [
    // It changes places with the next one.
    if (next != null)
      (
        icon: ZIcon.down,
        text: 'Do later',
        danger: false,
        onTap: () => unawaited(controller.move(next.id, next.place)),
      ),
    (
      icon: ZIcon.swap,
      text: 'Switch out for',
      danger: false,
      onTap: () => unawaited(_switchOut(page, controller, exerciseId)),
    ),
    if (!cardio) ..._setActions(page, controller, exerciseId),
    (
      icon: ZIcon.delete,
      text: 'Remove from today',
      danger: true,
      onTap: () => unawaited(_remove(page, controller, exerciseId)),
    ),
  ]);
}

/// The sets of a strength exercise: one more or less, a warm-up, a wind-down.
List<_Action> _setActions(
  BuildContext page,
  RunningController controller,
  String exerciseId,
) {
  _Action add(ZIcon icon, String text, SetKind kind) => (
    icon: icon,
    text: text,
    danger: false,
    onTap: () => unawaited(controller.addSet(exerciseId, kind)),
  );
  final exercise = controller.exercise(exerciseId);
  final removable = exercise == null ? null : removableSet(exercise);
  return [
    add(ZIcon.add, 'Add a set', SetKind.normal),
    if (removable != null)
      (
        icon: ZIcon.less,
        text: 'Remove a set',
        danger: false,
        onTap: () => unawaited(
          removeSetNoted(
            page,
            controller,
            exerciseId,
            setName(exercise!.kinds, exercise.sets.indexOf(removable)),
          ),
        ),
      ),
    add(ZIcon.warmUp, 'Add a warm-up', SetKind.warmUp),
    add(ZIcon.windDown, 'Add a wind-down', SetKind.windDown),
  ];
}

/// Removes the set and says so on [page], with Undo. Without [setId] the last
/// open one goes.
// policy: allow-public-api the options and the bin of an open set
Future<void> removeSetNoted(
  BuildContext page,
  RunningController controller,
  String exerciseId,
  String name, {
  String? setId,
}) async {
  final undo = await controller.removeSet(exerciseId, setId: setId);
  if (undo == null || !page.mounted) return;
  showZNote(
    page,
    '$name removed',
    onUndo: () => unawaited(controller.undo(undo)),
  );
}

Future<void> _switchOut(
  BuildContext page,
  RunningController controller,
  String exerciseId,
) async {
  final old = controller.exercise(exerciseId)?.exercise;
  if (old == null || !page.mounted) return;
  final chosen = await Routes.pickReplacement(
    page,
    replacing: old.id,
    unavailable: _inWorkout(controller),
  );
  final replacement = chosen == null
      ? null
      : controller.stores.exercises.byId(chosen);
  if (replacement != null) await controller.swap(exerciseId, replacement);
}

/// The next unfinished exercise after [exerciseId], and the place of
/// [exerciseId] among all with the finished ones above, which that one takes.
({String id, int place})? _after(
  RunningController controller,
  String exerciseId,
) {
  final exercises = controller.workout?.exercises ?? const [];
  final open = [
    for (final e in exercises)
      if (!e.isDone) e.id,
  ];
  final at = open.indexOf(exerciseId);
  if (at < 0 || at + 1 >= open.length) return null;
  return (id: open[at + 1], place: exercises.length - open.length + at);
}

Future<void> _remove(
  BuildContext page,
  RunningController controller,
  String exerciseId,
) async {
  final name = controller.exercise(exerciseId)?.exercise.name;
  final undo = await controller.remove(exerciseId);
  if (undo == null || !page.mounted) return;
  showZNote(
    page,
    '$name removed',
    onUndo: () => unawaited(controller.undo(undo)),
  );
}

/// "Add exercise": the exercise picker, where the most used come first.
Future<void> addExercises(
  BuildContext page,
  RunningController controller,
) async {
  final chosen = await Routes.pickExercises(page);
  await controller.addChosen(chosen);
}

/// A sheet of rows. A tap closes it and then acts.
void _showActions(BuildContext page, String title, List<_Action> actions) {
  unawaited(
    showZSheet<void>(
      page,
      title: title,
      builder: (sheet) => DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: sheet.z.line)),
        ),
        child: Column(
          children: [
            for (final (index, action) in actions.indexed)
              ZRow(
                kind: ZRowKind.menu,
                title: action.text,
                danger: action.danger,
                leading: SizedBox.square(
                  dimension: 22,
                  child: ZGlyph(
                    action.icon,
                    size: 22,
                    color: action.danger ? sheet.z.danger : sheet.z.ink,
                  ),
                ),
                divider: index < actions.length - 1,
                onTap: () {
                  Navigator.of(sheet).pop();
                  action.onTap();
                },
              ),
          ],
        ),
      ),
    ),
  );
}
