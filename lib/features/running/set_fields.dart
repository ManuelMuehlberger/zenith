import 'package:material_ui/material_ui.dart';

import '../../domain/plan.dart';
import '../../domain/session.dart';
import '../../domain/weight_step.dart';
import '../../domain/wording.dart';
import '../../ui/training/number_field.dart';
import 'card_sizes.dart';
import 'face_context.dart';
import 'window_gestures.dart';

/// The two large fields of a strength set, weight and reps.
class SetFields extends StatelessWidget {
  const SetFields({
    required this.face,
    required this.exercise,
    required this.set,
    this.height = fieldHeight,
    super.key,
  });
  final FaceContext face;
  final SessionExercise exercise;
  final SessionSet set;
  final double height;

  void _enter(SetEntry entry) => face.controller.enter(exercise.id, set, entry);

  void _open(ValueKind kind) => face.onPick(
    ValuePick(exerciseId: exercise.id, setId: set.id, kind: kind),
  );

  @override
  Widget build(BuildContext context) {
    final controller = face.controller;
    final unit = controller.unit;
    return ListenableBuilder(
      listenable: controller.drafts,
      builder: (context, _) {
        final entry = controller.entryOf(set);
        return TurnRow(
          // Another set gets new fields, so that no open wheel stays on it.
          key: ValueKey(set.id),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: cardPad),
            child: Row(
              spacing: 8,
              children: [
                Expanded(
                  flex: 115,
                  child: NumberField(
                    value: shownWeight(entry.kg, unit),
                    grid: weightGrid(
                      exercise.exercise.equipment,
                      unit,
                      dumbbells: controller.dumbbells,
                    ),
                    min: leastWeight(exercise.exercise.equipment, unit),
                    max: heaviestShown,
                    unit: unit.name,
                    equipment: exercise.exercise.equipment,
                    label: 'Weight',
                    height: height,
                    open: face.picks(set, ValueKind.weight),
                    onChanged: (value) {
                      // What was tapped onto the bar no longer says the weight.
                      if (!controller.isAhead(exercise.id, set)) {
                        controller.keepPlates(exercise.id, null);
                      }
                      _enter(
                        SetEntry.strength(
                          reps: controller.entryOf(set).reps,
                          kg: value / weightIn(1, unit),
                        ),
                      );
                    },
                    onOpen: () => _open(ValueKind.weight),
                  ),
                ),
                Expanded(
                  flex: 100,
                  child: NumberField(
                    value: entry.reps.toDouble(),
                    grid: const StepGrid(1),
                    min: 1,
                    max: mostReps.toDouble(),
                    unit: 'reps',
                    label: 'Reps',
                    height: height,
                    open: face.picks(set, ValueKind.reps),
                    onChanged: (value) => _enter(
                      SetEntry.strength(
                        reps: value.round(),
                        kg: controller.entryOf(set).kg,
                      ),
                    ),
                    onOpen: () => _open(ValueKind.reps),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
