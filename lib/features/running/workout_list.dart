import 'package:material_ui/material_ui.dart';

import '../../theme/zenith_tokens.dart';
import '../../ui/controls.dart';
import 'exercise_rows.dart';
import 'finish_sheets.dart';
import 'menu_sheets.dart';
import 'open_exercise.dart';
import 'running_controller.dart';

/// All exercises on a line, one of them open, then "Add exercise" and, when
/// every set is logged, "Finish workout".
class WorkoutList extends StatelessWidget {
  const WorkoutList({
    required this.controller,
    required this.rowKey,
    super.key,
  });
  final RunningController controller;

  /// The key of the row of an exercise, to scroll to it.
  final Key Function(String exerciseId) rowKey;

  @override
  Widget build(BuildContext context) {
    final workout = controller.workout!;
    final exercises = workout.exercises;
    final finished =
        exercises.isNotEmpty && exercises.every((exercise) => exercise.isDone);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (index, exercise) in exercises.indexed)
          KeyedSubtree(
            key: rowKey(exercise.id),
            child: exercise.id == workout.currentExerciseId
                ? OpenExercise(controller: controller, exercise: exercise)
                : ClosedExerciseRow(
                    exercise: exercise,
                    unit: controller.unit,
                    first: index == 0,
                    onTap: () => controller.select(exercise.id),
                  ),
          ),
        AddExerciseRow(
          first: exercises.isEmpty,
          onTap: () => showAddExerciseSheet(context, controller),
        ),
        if (finished)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, ZSize.margin, 20, 20),
            child: ZButton(
              'Finish workout',
              kind: ZButtonKind.training,
              onPressed: () => askToFinish(context, controller),
            ),
          )
        else
          const SizedBox(height: 32),
      ],
    );
  }
}
