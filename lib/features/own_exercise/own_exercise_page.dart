import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../app/pick_picture.dart';
import '../../domain/exercise.dart';
import '../../domain/muscle.dart';
import '../../domain/stores.dart';
import '../../ui/controls.dart';
import '../../ui/surfaces.dart';
import 'equipment_picker.dart';
import 'form_cards.dart';
import 'muscle_picker.dart';
import 'own_exercise_controller.dart';
import 'picture_row.dart';

/// The form of a new exercise, or of the own exercise [editId], which is stored
/// with every change. A new one pops with its id after saving.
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
  late final AppLifecycleListener _lifecycle;

  /// Shows notes once the page is gone.
  OverlayState? _overlay;

  @override
  void initState() {
    super.initState();
    // The app can end in the background, so nothing waits there.
    _lifecycle = AppLifecycleListener(
      onStateChange: (state) {
        if (state != AppLifecycleState.resumed) _flush();
      },
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _overlay = Navigator.of(context).overlay;
    _controller ??= OwnExerciseController(
      AppScope.of(context).exercises,
      name: widget.name,
      editId: widget.editId,
      onWriteFailed: () => _noteHere("Couldn't save the exercise"),
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _controller?.dispose();
    super.dispose();
  }

  void _flush() => unawaited(_controller?.flush());

  /// A note on the page, or where the user landed after it.
  void _noteHere(String text) {
    if (mounted) {
      showZNote(context, text);
    } else if (_overlay case final overlay? when overlay.mounted) {
      showZNoteOn(overlay, text);
    }
  }

  /// Says what changed, with a way back.
  void _left() {
    final left = _controller!.leave();
    if (left == null) return;
    showZNote(
      context,
      '${left.name} changed',
      onUndo: () => unawaited(_takeBack(left.undo)),
    );
  }

  Future<void> _takeBack(Undo undo) async {
    try {
      await undo();
    } catch (_) {
      _noteHere("Couldn't undo");
    }
  }

  /// Stores when a field inside [child] loses the focus.
  Widget _field(Widget child) => Focus(
    canRequestFocus: false,
    skipTraversal: true,
    includeSemantics: false,
    onFocusChange: (focused) {
      if (!focused) _flush();
    },
    child: child,
  );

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
        final page = ZPage(
          header: ZHeader(
            title: widget.editId == null ? 'New exercise' : 'Edit exercise',
          ),
          // A change of an existing one is stored at once: the button only
          // says what is missing.
          bottom: controller.editing && missing == null
              ? null
              : ZButton(
                  missing ?? 'Save exercise',
                  onPressed: missing == null ? () => unawaited(_save()) : null,
                ),
          children: [
            _field(NameCard(controller)),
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
            _field(NotesCard(controller.noteField)),
          ],
        );
        return PopScope(
          onPopInvokedWithResult: (didPop, _) {
            if (didPop) _left();
          },
          child: page,
        );
      },
    );
  }
}
