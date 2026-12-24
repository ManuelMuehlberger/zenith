import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../app/pick_picture.dart';
import '../../app/routes.dart';
import '../../app/start_workout.dart';
import '../../domain/profile.dart';
import '../../domain/stores.dart';
import '../../theme/palettes.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/controls.dart';
import '../../ui/icons.dart';
import '../../ui/press.dart';
import '../../ui/surfaces.dart';
import 'cover_sheet.dart';
import 'exercise_list.dart';
import 'exercise_sheet.dart';
import 'menu_sheets.dart';
import 'plan_card.dart';
import 'plan_controller.dart';
import 'unsaved_sheets.dart';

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

  /// How far from the left edge the back swipe of iOS begins.
  static const double _edge = 20;

  /// How far that swipe has to go to count.
  static const double _swipe = 60;
  double _swiped = 0;

  /// A save or a question is under way, a second tap waits.
  var _busy = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_controller != null) return;
    final stores = AppScope.of(context);
    _controller = PlanController(
      store: stores.plans,
      exercises: stores.exercises,
      planId: widget.planId,
      folderId: widget.folderId,
      pickImage: widget.pickImage,
      onWriteFailed: () => _note("Couldn't save the workout"),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) => _otherUnsaved());
  }

  /// Unsaved changes of another workout are not to be written over: they are
  /// settled first.
  Future<void> _otherUnsaved() async {
    if (!mounted) return;
    final other = AppScope.of(context).plans.unsaved;
    if (other == null || other.id == _controller!.plan.id) return;
    final edit = await offerUnsaved(context, mustChoose: true);
    if (edit != null && mounted) await Routes.plan(context, edit.id);
  }

  Future<void> _save() async {
    if (_busy) return;
    _busy = true;
    FocusManager.instance.primaryFocus?.unfocus();
    await _controller!.save();
    _busy = false;
  }

  /// Asks what happens with the changes, then leaves unless editing goes on.
  Future<void> _leave() async {
    if (_busy) return;
    _busy = true;
    FocusManager.instance.primaryFocus?.unfocus();
    final controller = _controller!;
    final navigator = Navigator.of(context);
    final choice = await askToSave(context, controller.name);
    var leaves = false;
    switch (choice) {
      case UnsavedChoice.save:
        leaves = await controller.save();
      case UnsavedChoice.discard:
        await controller.discard();
        leaves = true;
      case UnsavedChoice.edit || null:
        break;
    }
    _busy = false;
    if (leaves && mounted) navigator.pop();
  }

  @override
  void dispose() {
    _controller?.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _note(String text, {VoidCallback? onUndo}) {
    if (mounted) showZNote(context, text, onUndo: onUndo);
  }

  Future<void> _start() async {
    final controller = _controller!;
    FocusManager.instance.primaryFocus?.unfocus();
    if (!await controller.save() || !mounted) return;
    try {
      await startWorkout(context, plan: controller.plan);
    } catch (_) {
      _note("Couldn't start the workout");
    }
  }

  Future<void> _add() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final ids = await Routes.pickExercises(context);
    if (mounted) _controller!.addExercises(ids);
  }

  Future<void> _swap(String plannedId) async {
    final ids = await Routes.pickExercises(context, single: true);
    if (ids.isEmpty || !mounted) return;
    final controller = _controller!;
    final old = controller.swap(plannedId, ids.first);
    if (old == null) return;
    final name = controller.plan.exercises[old.index].exercise.name;
    _note(
      'Swapped for $name',
      onUndo: () => unawaited(controller.restore(old, replacing: true)),
    );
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
    showExerciseSheet(
      context,
      _controller!,
      plannedId: plannedId,
      unit: unit,
      restTimer: AppScope.of(context).profile.profile?.restTimer ?? true,
      onSwap: () => unawaited(_swap(plannedId)),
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
        onUndo: () => unawaited(_takeBack(takeBack, navigator: navigator)),
      );
    }
    navigator.pop();
  }

  /// Runs an undo. It can outlive the page, so a failure is then shown through
  /// [navigator].
  Future<void> _takeBack(Undo undo, {NavigatorState? navigator}) async {
    try {
      await undo();
    } catch (_) {
      const text = "Couldn't undo";
      if (mounted) {
        _note(text);
      } else if (navigator != null && navigator.mounted) {
        _noteOn(navigator.overlay!, text);
      }
    }
  }

  /// A note needs a context inside the overlay, which a closed page has not.
  static void _noteOn(OverlayState overlay, String text) {
    late final OverlayEntry entry;
    entry = OverlayEntry(
      builder: (context) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (context.mounted) showZNote(context, text);
          entry
            ..remove()
            ..dispose();
        });
        return const SizedBox.shrink();
      },
    );
    overlay.insert(entry);
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller!;
    final profile = AppScope.of(context).profile;
    return ListenableBuilder(
      listenable: Listenable.merge([controller, profile]),
      builder: (context, _) {
        final plan = controller.plan;
        final unit = profile.profile?.unit ?? WeightUnit.kg;
        final changed = controller.changed;
        final page = ZPage(
          controller: _scroll,
          header: ZHeader(
            trailing: _MoreButton(
              onTap: () {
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
          bottom: changed
              ? ZButton(
                  controller.stored ? 'Save changes' : 'Save workout',
                  onPressed: () => unawaited(_save()),
                )
              : null,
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
            if (plan.exercises.isNotEmpty) ...[
              ExerciseList(
                exercises: plan.exercises,
                unit: unit,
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
          canPop: !changed,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) unawaited(_leave());
          },
          // iOS drops its back swipe while the page may not just close.
          child: changed && Theme.of(context).platform == TargetPlatform.iOS
              ? _withBackSwipe(page)
              : page,
        );
      },
    );
  }

  Widget _withBackSwipe(Widget page) => Stack(
    children: [
      page,
      PositionedDirectional(
        start: 0,
        top: 0,
        bottom: 0,
        width: _edge,
        child: GestureDetector(
          behavior: HitTestBehavior.translucent,
          excludeFromSemantics: true,
          onHorizontalDragStart: (_) => _swiped = 0,
          onHorizontalDragUpdate: (drag) => _swiped += drag.delta.dx,
          onHorizontalDragEnd: (_) {
            if (_swiped > _swipe) unawaited(_leave());
          },
        ),
      ),
    ],
  );
}

/// The header circle with three bold dots. `ZIconButton` draws them thinner
/// than this page has them.
class _MoreButton extends StatelessWidget {
  const _MoreButton({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ZTap(
    label: 'Cover, folder and more',
    corner: ZSize.headerButton / 2,
    onTap: onTap,
    child: Container(
      width: ZSize.headerButton,
      height: ZSize.headerButton,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: context.z.card,
        boxShadow: ZShadows.header,
      ),
      child: ZGlyph(ZIcon.moreHorizontal, stroke: 3.4, color: context.z.ink),
    ),
  );
}
