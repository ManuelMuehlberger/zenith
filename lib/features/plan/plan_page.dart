import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../app/pick_picture.dart';
import '../../app/routes.dart';
import '../../app/start_workout.dart';
import '../../domain/profile.dart';
import '../../domain/set_start.dart';
import '../../domain/stores.dart';
import '../../ui/controls.dart';
import '../../ui/icons.dart';
import '../../ui/progress_card.dart';
import '../../ui/surfaces.dart';
import 'cover_sheet.dart';
import 'exercise_list.dart';
import 'exercise_sheet.dart';
import 'menu_sheets.dart';
import 'plan_card.dart';
import 'plan_controller.dart';

/// One workout, to change or with [planId] null to create, then in the folder
/// [folderId].
class PlanPage extends StatefulWidget {
  const PlanPage({
    this.planId,
    this.folderId,
    this.pickImage = _pickCover,
    super.key,
  });
  final String? planId;
  final String? folderId;
  final PickImage pickImage;

  static Future<String?> _pickCover() => pickFromLibrary(longestSide: 1024);

  @override
  State<PlanPage> createState() => _PlanPageState();
}

class _PlanPageState extends State<PlanPage> {
  PlanController? _controller;
  final _scroll = ScrollController();

  late final AppLifecycleListener _lifecycle;

  /// "Save workout" closed the page.
  var _saved = false;

  /// Shows notes once the page is gone.
  OverlayState? _overlay;

  @override
  void initState() {
    super.initState();
    // The app can end in the background, so nothing waits there.
    _lifecycle = AppLifecycleListener(
      onStateChange: (state) {
        if (state != AppLifecycleState.resumed) {
          unawaited(_controller?.flush());
        }
      },
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _overlay = Navigator.of(context).overlay;
    if (_controller != null) return;
    final stores = AppScope.of(context);
    _controller = PlanController(
      store: stores.plans,
      exercises: stores.exercises,
      planId: widget.planId,
      folderId: widget.folderId,
      pickImage: widget.pickImage,
      onWriteFailed: () => _noteHere("Couldn't save the workout"),
    );
  }

  /// A note on the page, or where the user landed after it.
  void _noteHere(String text) {
    if (mounted) {
      _note(text);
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
      _saved ? '${_controller!.name} saved' : left.text,
      onUndo: () => unawaited(_takeBack(left.undo)),
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _controller?.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _note(String text, {VoidCallback? onUndo}) {
    if (mounted) showZNote(context, text, onUndo: onUndo);
  }

  /// Keeps a new workout and closes the page, which says so.
  Future<void> _save() async {
    FocusManager.instance.primaryFocus?.unfocus();
    if (!await _controller!.flush() || !mounted) return;
    // A second tap, or Back in the meantime, has closed it already.
    if (!(ModalRoute.of(context)?.isCurrent ?? false)) return;
    _saved = true;
    Navigator.of(context).pop();
  }

  Future<void> _start() async {
    final controller = _controller!;
    FocusManager.instance.primaryFocus?.unfocus();
    if (!await controller.flush() || !mounted) return;
    try {
      await startWorkout(context, plan: controller.toStart);
    } catch (_) {
      _note("Couldn't start the workout");
    }
  }

  Future<void> _add() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final ids = await Routes.pickExercises(context);
    if (mounted) _controller!.addExercises(ids);
  }

  /// Whether another exercise took its place.
  Future<bool> _swap(String plannedId) async {
    final ids = await Routes.pickExercises(context, single: true);
    if (ids.isEmpty || !mounted) return false;
    final controller = _controller!;
    final old = controller.swap(plannedId, ids.first);
    if (old == null) return false;
    final name = controller.plan.exercises[old.index].exercise.name;
    _note(
      'Swapped for $name',
      onUndo: () => unawaited(controller.restore(old, replacing: true)),
    );
    return true;
  }

  void _remove(String plannedId) {
    final controller = _controller!;
    final removed = controller.remove(plannedId);
    if (removed == null) return;
    _note(
      '${removed.exercise.exercise.name} removed',
      onUndo: () => unawaited(controller.restore(removed)),
    );
  }

  void _open(String plannedId, WeightUnit unit) {
    FocusManager.instance.primaryFocus?.unfocus();
    final exercise = _controller!.exercise(plannedId)?.exercise.id;
    showExerciseSheet(
      context,
      _controller!,
      plannedId: plannedId,
      unit: unit,
      dumbbells: AppScope.of(context).profile.profile?.dumbbells,
      last: exercise == null
          ? const []
          : lastTime(
              AppScope.of(context).history.workouts,
              exercise,
              planId: _controller!.plan.id,
            ),
      restTimer: AppScope.of(context).profile.profile?.restTimer ?? true,
      onSwap: () => _swap(plannedId),
      onRemove: () => _remove(plannedId),
    );
  }

  Future<void> _duplicate() async {
    final undo = await _controller!.duplicate();
    if (undo == null) {
      _note("Couldn't duplicate the workout");
      return;
    }
    _note('Workout duplicated', onUndo: () => unawaited(_takeBack(undo)));
  }

  /// Deletes, leaves the page and offers Undo where the user lands.
  Future<void> _delete() async {
    final controller = _controller!;
    final name = controller.name;
    final navigator = Navigator.of(context);
    final Undo? undo;
    try {
      undo = await controller.delete();
    } catch (_) {
      _note("Couldn't delete the workout");
      return;
    }
    if (!mounted) return;
    if (undo != null) {
      final takeBack = undo;
      showZNote(
        context,
        '$name deleted',
        onUndo: () => unawaited(_takeBack(takeBack)),
      );
    }
    navigator.pop();
  }

  /// Runs an undo. It can outlive the page.
  Future<void> _takeBack(Undo undo) async {
    try {
      await undo();
    } catch (_) {
      _noteHere("Couldn't undo");
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller!;
    final stores = AppScope.of(context);
    final profile = stores.profile;
    return ListenableBuilder(
      listenable: Listenable.merge([controller, profile, stores.insights]),
      builder: (context, _) {
        final plan = controller.plan;
        final unit = profile.profile?.unit ?? WeightUnit.kg;
        final next = nextSetsOf(
          stores.history.workouts,
          unit,
          dumbbells: profile.profile?.dumbbells,
        );
        final progress = stores.insights.workoutProgress(plan.id);
        final page = ZPage(
          controller: _scroll,
          bottom: controller.isNew
              ? ZButton(
                  'Save workout',
                  onPressed: controller.stored
                      ? () => unawaited(_save())
                      : null,
                )
              : null,
          header: ZHeader(
            trailing: ZIconButton(
              ZIcon.moreHorizontal,
              label: 'Cover, folder and more',
              filled: true,
              onPressed: () {
                FocusManager.instance.primaryFocus?.unfocus();
                showPlanMenu(
                  context,
                  controller,
                  onDuplicate: () => unawaited(_duplicate()),
                  onDelete: () => unawaited(_delete()),
                );
              },
            ),
          ),
          children: [
            PlanCard(
              controller: controller,
              onCover: () {
                FocusManager.instance.primaryFocus?.unfocus();
                showCoverSheet(context, controller);
              },
              onStart: () => unawaited(_start()),
              onAdd: () => unawaited(_add()),
            ),
            if (progress != null && progress.times.length >= 2)
              ZProgressCard(
                progress,
                today: stores.now(),
                onTap: () {
                  FocusManager.instance.primaryFocus?.unfocus();
                  unawaited(Routes.workoutProgress(context, progress.planId));
                },
              ),
            if (plan.exercises.isNotEmpty) ...[
              ExerciseList(
                exercises: plan.exercises,
                unit: unit,
                next: (planned) => next(plan.id, planned),
                onOpen: (id) => _open(id, unit),
                onMove: controller.move,
              ),
              ZButton(
                'Add exercises',
                kind: ZButtonKind.dashed,
                icon: ZIcon.add,
                onPressed: () => unawaited(_add()),
              ),
            ],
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
