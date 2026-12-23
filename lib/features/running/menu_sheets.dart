import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../domain/exercise.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/icons.dart';
import '../../ui/surfaces.dart';
import 'running_controller.dart';

/// How many exercises the add sheet offers before "All exercises".
const _offered = 5;

typedef _Action = ({ZIcon icon, String text, VoidCallback onTap});

Set<String> _inWorkout(RunningController controller) => {
  for (final e in controller.workout?.exercises ?? const []) e.exercise.id,
};

/// Swap, add a set, remove from today. Changes here never change the plan.
void showOptionsSheet(
  BuildContext page,
  RunningController controller,
  String exerciseId,
) {
  final exercise = controller.exercise(exerciseId)?.exercise;
  if (exercise == null) return;
  final cardio = exercise.kind == ExerciseKind.cardio;
  final inWorkout = _inWorkout(controller);
  _showActions(page, exercise.name, [
    for (final other
        in controller.stores.exercises
            .alternativesFor(exercise.id)
            .where((e) => !inWorkout.contains(e.id)))
      (
        icon: ZIcon.swap,
        text: 'Swap for ${other.name}',
        onTap: () => unawaited(controller.swap(exerciseId, other)),
      ),
    if (!cardio)
      (
        icon: ZIcon.add,
        text: 'Add a set',
        onTap: () => unawaited(controller.addSet(exerciseId)),
      ),
    (
      icon: ZIcon.delete,
      text: 'Remove from today',
      onTap: () => unawaited(_remove(page, controller, exerciseId)),
    ),
  ]);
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

/// The most used exercises that are not in the workout, and the picker.
void showAddExerciseSheet(BuildContext page, RunningController controller) {
  final inWorkout = _inWorkout(controller);
  _showActions(page, 'Add exercise', [
    for (final exercise
        in controller.stores.exercises.all
            .where((e) => !inWorkout.contains(e.id))
            .take(_offered))
      (
        icon: ZIcon.add,
        text: exercise.name,
        onTap: () => unawaited(controller.add(exercise)),
      ),
    (
      icon: ZIcon.search,
      text: 'All exercises',
      onTap: () => unawaited(_pick(page, controller)),
    ),
  ]);
}

Future<void> _pick(BuildContext page, RunningController controller) async {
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
                leading: SizedBox.square(
                  dimension: 22,
                  child: ZGlyph(action.icon, size: 22, color: sheet.z.ink),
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
