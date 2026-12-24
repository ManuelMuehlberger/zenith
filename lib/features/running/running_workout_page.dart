import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/semantics.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../domain/session.dart';
import '../../domain/stores.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/surfaces.dart';
import 'close_layer.dart';
import 'face_context.dart';
import 'finish_sheets.dart';
import 'keep_awake.dart';
import 'menu_sheets.dart';
import 'progress_line.dart';
import 'running_controller.dart';
import 'running_header.dart';
import 'title_overlay.dart';
import 'value_panel.dart';
import 'window_motion.dart';
import 'workout_window.dart';

/// What the window has to follow when the store changes it.
typedef _Seen = ({List<String> ids, String? current, int logged, bool done});

_Seen _seenOf(RunningWorkout workout) {
  final sets = [for (final exercise in workout.exercises) ...exercise.sets];
  final logged = sets.where((set) => set.logged != null).length;
  return (
    ids: [for (final exercise in workout.exercises) exercise.id],
    current: workout.currentExerciseId,
    logged: logged,
    done: sets.isNotEmpty && logged == sets.length,
  );
}

/// The running workout: the header, and one window with all exercises.
class RunningWorkoutPage extends StatefulWidget {
  const RunningWorkoutPage({super.key});

  @override
  State<RunningWorkoutPage> createState() => _RunningWorkoutPageState();
}

class _RunningWorkoutPageState extends State<RunningWorkoutPage>
    with TickerProviderStateMixin {
  RunningController? _controller;
  WindowMotion? _motion;
  _Seen? _seen;
  ValuePick? _pick;
  Timer? _restEnd;

  /// The end of the rest a timer waits for.
  DateTime? _restUntil;

  /// The page showed a workout. Once that is finished or discarded, the page
  /// is empty while it is left.
  var _hadWorkout = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final stores = AppScope.of(context);
    if (_controller?.stores != stores) {
      _release();
      final controller = RunningController(stores: stores, onError: _say);
      _controller = controller;
      stores.session.addListener(_follow);
      stores.liveTarget?.addListener(_addFromCard);
      WidgetsBinding.instance.addPostFrameCallback((_) => _addFromCard());
      if (controller.workout case final workout?) _open(workout);
    }
    _motion?.calm = ZMotion.calm(context);
  }

  /// "Add exercise" on the live card opens this page with its sheet.
  void _addFromCard() {
    final target = _controller?.stores.liveTarget;
    if (!mounted || target?.value != LiveTarget.addExercise) return;
    target!.value = null;
    showAddExerciseSheet(context, _controller!);
  }

  void _say(String failure) {
    if (mounted) showZNote(context, failure);
  }

  /// Where the window stands when the page opens.
  void _open(RunningWorkout workout) {
    final seen = _seen = _seenOf(workout);
    final at = _indexOf(seen, seen.current);
    _motion = WindowMotion(
      this,
      position: seen.done
          ? seen.ids.length + 1
          : seen.logged == 0 && at <= 0
          ? 0
          : at + 1,
      onSettled: _select,
    );
  }

  int _indexOf(_Seen seen, String? id) => id == null ? 0 : seen.ids.indexOf(id);

  /// The store follows the exercise in the window once it has settled.
  void _select() {
    final controller = _controller!;
    final workout = controller.workout;
    if (workout == null) return;
    final index = (_motion!.aim - 1).clamp(0, workout.exercises.length);
    if (index == workout.exercises.length) return;
    final id = workout.exercises[index].id;
    if (id != workout.currentExerciseId) unawaited(controller.select(id));
  }

  /// Rolls to another exercise when the store moved on, and stays on the one
  /// in the window when only the order changed.
  void _follow() {
    final workout = _controller?.workout;
    if (workout == null) return;
    final before = _seen;
    if (before == null) return _open(workout);
    final seen = _seen = _seenOf(workout);
    final motion = _motion!;
    final current = _indexOf(seen, seen.current) + 1;
    final next = seen.done ? seen.ids.length + 1 : current;
    final last = seen.done ? seen.ids.length + 1 : seen.ids.length;
    if (seen.logged > before.logged) {
      _closePick();
      motion.glideTo(next);
    } else if (!listEquals(before.ids, seen.ids)) {
      _closePick();
      motion.jumpTo(next);
    } else if (before.current != seen.current && motion.aim > 0) {
      motion.glideTo(current);
    } else if (motion.aim > last) {
      motion.jumpTo(current);
    }
  }

  void _openPick(ValuePick pick) {
    setState(() => _pick = pick);
    // The large cover makes room for the sheet.
    if (_motion!.aim == 0) _motion!.glideTo(1);
  }

  void _closePick() {
    if (_pick == null || !mounted) return;
    setState(() => _pick = null);
  }

  /// The rest that still runs. The card opens by itself at its end.
  RestTimer? _resting() {
    final controller = _controller!;
    final on = controller.stores.profile.profile?.restTimer ?? true;
    final rest = on ? controller.session.rest : null;
    final left = rest?.endsAt.difference(controller.stores.now());
    final running = left != null && left > Duration.zero;
    final until = running ? rest!.endsAt : null;
    if (until != _restUntil) {
      _restUntil = until;
      _restEnd?.cancel();
      _restEnd = running ? Timer(left, _restOver) : null;
    }
    return running ? rest : null;
  }

  /// The end of the rest is announced, not each second (AX4).
  void _restOver() {
    if (!mounted) return;
    setState(() {});
    unawaited(
      SemanticsService.sendAnnouncement(
        View.of(context),
        'Rest is over',
        TextDirection.ltr,
      ),
    );
  }

  void _release() {
    _controller?.session.removeListener(_follow);
    _controller?.stores.liveTarget?.removeListener(_addFromCard);
    _controller?.dispose();
    _motion?.dispose();
    _motion = null;
    _seen = null;
  }

  @override
  void dispose() {
    _restEnd?.cancel();
    _release();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller!;
    return ListenableBuilder(
      listenable: Listenable.merge([
        controller,
        controller.session,
        controller.stores.profile,
        controller.stores.exercises,
      ]),
      builder: (context, _) {
        final workout = controller.workout;
        if (workout == null) {
          if (_hadWorkout) return ColoredBox(color: context.z.page);
          return const ZPage(
            header: ZHeader(),
            children: [Center(child: Text('No workout is running'))],
          );
        }
        _hadWorkout = true;
        return KeepAwake(child: _scaffold(context, workout));
      },
    );
  }

  Widget _scaffold(BuildContext context, RunningWorkout workout) => PopScope(
    canPop: _pick == null,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) _closePick();
    },
    child: CloseLayerHost(
      child: Scaffold(
        backgroundColor: context.z.page,
        body: SafeArea(
          bottom: false,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: ZSize.maxContentWidth,
              ),
              child: LayoutBuilder(
                builder: (context, box) =>
                    _page(context, workout, box.maxHeight),
              ),
            ),
          ),
        ),
      ),
    ),
  );

  Widget _page(BuildContext context, RunningWorkout workout, double height) {
    final controller = _controller!;
    final motion = _motion!;
    final titles = TitleSizes(context, height: height);
    // The large cover comes out as long as no set is logged.
    final first = _seen!.logged == 0 && titles.cover > 0 ? 0 : 1;
    if (motion.aim < first) motion.jumpTo(first);
    final pick = _pick;
    return Stack(
      fit: StackFit.expand,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            RunningHeader(
              height: titles.row,
              progress: _progress(workout),
              onFinish: () => askToFinish(context, controller),
            ),
            Expanded(
              child: WorkoutWindow(
                controller: controller,
                motion: motion,
                workout: workout,
                titles: titles,
                first: first,
                rest: _resting(),
                pick: pick,
                onPick: _openPick,
                onClosePick: _closePick,
                onOptions: (id) => showOptionsSheet(context, controller, id),
                onAdd: () => showAddExerciseSheet(context, controller),
                onFinish: () => askToFinish(context, controller),
                sheet: pick == null
                    ? null
                    : ValuePanel(
                        controller: controller,
                        pick: pick,
                        onClose: _closePick,
                      ),
              ),
            ),
          ],
        ),
        AnimatedBuilder(
          animation: motion.position,
          builder: (context, _) => TitleOverlay(
            workout: workout,
            sizes: titles,
            now: controller.stores.now,
            shown: first == 1 ? 1 : motion.position.value.clamp(0, 1),
          ),
        ),
      ],
    );
  }

  Widget _progress(RunningWorkout workout) => ValueListenableBuilder(
    valueListenable: _motion!.target,
    builder: (context, aim, _) => ProgressLine(
      exercises: workout.exercises,
      currentId: workout.exercises.elementAtOrNull(aim > 0 ? aim - 1 : 0)?.id,
    ),
  );
}
