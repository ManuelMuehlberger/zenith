import 'package:material_ui/material_ui.dart';

import '../../domain/exercise.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/controls.dart';
import '../../ui/surfaces.dart';
import 'own_exercise_controller.dart';

/// The name, and whether it is strength or cardio.
class NameCard extends StatelessWidget {
  const NameCard(this.controller, {super.key});
  final OwnExerciseController controller;

  @override
  Widget build(BuildContext context) => ZCard(
    padding: const EdgeInsets.fromLTRB(18, 10, 18, 16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 14,
      children: [
        ZTextField(
          label: 'Name',
          kind: ZFieldKind.name,
          controller: controller.nameField,
        ),
        ZSegments<ExerciseKind>(
          choices: const [
            ZChoice(ExerciseKind.strength, 'Strength'),
            ZChoice(ExerciseKind.cardio, 'Cardio'),
          ],
          selected: controller.kind,
          onChanged: (kind) => controller.kind = kind,
        ),
      ],
    ),
  );
}

/// What to remember at the machine.
class NotesCard extends StatelessWidget {
  const NotesCard(this.notes, {super.key});
  final TextEditingController notes;

  @override
  Widget build(BuildContext context) => ZCard(
    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        Semantics(header: true, child: const Text('Notes', style: ZText.label)),
        ZTextField(
          label: 'Notes',
          hint: 'Setup, grip, seat height',
          maxLines: 3,
          controller: notes,
        ),
      ],
    ),
  );
}
