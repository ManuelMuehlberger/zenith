import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../app/pick_picture.dart';
import '../../domain/exercise.dart';
import '../../domain/muscle.dart';
import '../../ui/controls.dart';
import '../../ui/surfaces.dart';
import 'equipment_picker.dart';
import 'form_cards.dart';
import 'muscle_picker.dart';
import 'own_exercise_controller.dart';
import 'picture_row.dart';

/// The form of a new exercise, or of the own exercise [editId]. Pops with the
/// id after saving.
class OwnExercisePage extends StatefulWidget {
  const OwnExercisePage({
    this.name = '',
    this.editId,
    this.pickImage = pickFromLibrary,
    super.key,
  });
  final String name;
  final String? editId;
  final PickImage pickImage;

  @override
  State<OwnExercisePage> createState() => _OwnExercisePageState();
}

class _OwnExercisePageState extends State<OwnExercisePage> {
  OwnExerciseController? _controller;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _controller ??= OwnExerciseController(
      AppScope.of(context).exercises,
      name: widget.name,
      editId: widget.editId,
    );
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    try {
      final id = await _controller!.save();
      if (id != null && mounted) Navigator.of(context).pop(id);
    } catch (_) {
      if (mounted) showZNote(context, "Couldn't save the exercise");
    }
  }

  Future<void> _addPicture() async {
    try {
      final path = await widget.pickImage();
      if (path != null && mounted) _controller!.imagePath = path;
    } catch (_) {
      if (mounted) showZNote(context, "Couldn't add the picture");
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller!;
    final profile = AppScope.of(context).profile;
    return ListenableBuilder(
      listenable: Listenable.merge([controller, profile]),
      builder: (context, _) {
        final missing = controller.missing;
        return ZPage(
          header: ZHeader(
            title: widget.editId == null ? 'New exercise' : 'Edit exercise',
          ),
          bottom: ZButton(
            missing ?? 'Save exercise',
            onPressed: missing == null ? () => unawaited(_save()) : null,
          ),
          children: [
            NameCard(controller),
            if (controller.kind == ExerciseKind.strength)
              MusclePicker(
                controller: controller,
                shape: profile.profile?.figure ?? FigureShape.female,
              ),
            EquipmentPicker(
              choices: controller.choices,
              selected: controller.equipment,
              onChanged: (equipment) => controller.equipment = equipment,
            ),
            if (controller.kind == ExerciseKind.cardio) LevelCard(controller),
            PictureRow(
              path: controller.imagePath,
              onAdd: () => unawaited(_addPicture()),
              onRemove: () => controller.imagePath = null,
            ),
            NotesCard(controller.noteField),
          ],
        );
      },
    );
  }
}
