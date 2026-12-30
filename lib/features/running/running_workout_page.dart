import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/semantics.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../app/routes.dart';
import '../../domain/exercise.dart';
import '../../domain/lighter.dart';
import '../../domain/session.dart';
import '../../domain/stores.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/close_layer.dart';
import '../../ui/surfaces.dart';
import '../../ui/training.dart';
import 'card_sizes.dart';
import 'face_context.dart';
import 'finish_sheets.dart';
import 'keep_awake.dart';
import 'lighter_card.dart';
import 'menu_sheets.dart';
import 'new_best.dart';
import 'page_tint.dart';
import 'progress_line.dart';
import 'running_controller.dart';
import 'running_header.dart';
import 'title_overlay.dart';
import 'value_panel.dart';
import 'way_back.dart';
import 'window_faces.dart';
import 'window_motion.dart';
import 'workout_window.dart';

/// What the window has to follow when the store changes it.
typedef _Seen = ({
  List<String> ids,
  String? current,
  Set<String> logged,
  bool done,
});

_Seen _seenOf(RunningWorkout workout) {
  final sets = [for (final exercise in workout.exercises) ...exercise.sets];
  final logged = {
    for (final set in sets)
      if (set.logged != null) set.id,
  };
  return (
    ids: [for (final exercise in workout.exercises) exercise.id],
    current: workout.currentExerciseId,
    logged: logged,
    done: sets.isNotEmpty && logged.length == sets.length,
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

  /// The picker of "Add exercise" is open.
  var _adding = false;

  /// The way back was in the header, so the name comes back with a fade.
  var _wasAway = false;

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

  /// "Add exercise" on the live card opens this page with the picker.
  void _addFromCard() {
    final target = _controller?.stores.liveTarget;
    if (!mounted || target?.value != LiveTarget.addExercise) return;
    target!.value = null;
    unawaited(_add());
  }

  /// One picker at a time, also when the live card asks while it is open.
  Future<void> _add() async {
    if (_adding) return;
    _adding = true;
    try {
      await addExercises(context, _controller!);
    } finally {
      _adding = false;
    }
  }

  /// The page of the exercise. An own one that was deleted meanwhile has none.
  void _openExercise(String id) {
    final controller = _controller!;
    final exercise = controller.exercise(id)?.exercise;
    if (exercise == null) return;
    if (controller.stores.exercises.byId(exercise.id) == null) return;
    unawaited(Routes.exerciseInfo(context, exercise.id));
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
          : seen.logged.isEmpty && at <= 0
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
    if (seen.logged.length > before.logged.length) {
      _noteLogged(before, seen);
      _closePick();
      motion.glideTo(next);
    } else if (!listEquals(before.ids, seen.ids)) {
      _closePick();
      motion.jumpTo(next);
    } else if (before.current != seen.current && motion.aim > 0) {
      motion.glideTo(current);
    } else if (seen.done && !before.done) {
      // The last open set was removed: on to the card that says so.
      motion.glideTo(next);
    } else if (motion.aim > last) {
      motion.jumpTo(current);
    }
  }

  /// Logging keeps the exercises, so an undone removal does not count.
  void _noteLogged(_Seen before, _Seen seen) {
    final added = seen.logged.difference(before.logged);
    if (added.length == 1 && listEquals(before.ids, seen.ids)) {
      _controller!.noteLogged(added.first);
    }
  }

  /// A new best is said once with its break (AX4).
  void _announceBest(RestTimer? rest) {
    final best = breakBest(_controller!, rest);
    if (best == null || best.logged.announced) return;
    best.logged.announced = true;
    final text = 'New best, ${best.weight}';
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _announce(text);
    });
  }

  void _announce(String text) => unawaited(
    SemanticsService.sendAnnouncement(
      View.of(context),
      text,
      TextDirection.ltr,
    ),
  );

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
    _announce('Rest is over');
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
        return KeepAwake(
          child: MachineAhead(
            exercise: _shownExercise(workout),
            child: _scaffold(context, workout),
          ),
        );
      },
    );
  }

  /// The exercise in the window, as it is in the catalogue now.
  ExerciseInfo? _shownExercise(RunningWorkout workout) {
    final exercise = workout.exercises
        .where((exercise) => exercise.id == workout.currentExerciseId)
        .firstOrNull
        ?.exercise;
    if (exercise == null) return null;
    return _controller!.stores.exercises.byId(exercise.id) ?? exercise;
  }

  Widget _scaffold(BuildContext context, RunningWorkout workout) => PopScope(
    canPop: _pick == null,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) _closePick();
    },
    child: CloseLayerHost(
      child: Scaffold(
        backgroundColor: context.z.page,
        body: Stack(
          fit: StackFit.expand,
          children: [
            PageTint(color: workout.color),
            SafeArea(
              bottom: false,
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    maxWidth: ZSize.maxContentWidth,
                  ),
                  child: LayoutBuilder(
                    builder: (context, box) =>
                        _page(context, workout, box.biggest),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );

  TitleSizes _titles(BuildContext context, RunningWorkout workout, Size size) {
    final first = workout.exercises.firstOrNull;
    final sizes = CardSizes(context, cardWidth: size.width - 2 * ZSize.margin);
    return TitleSizes(
      context,
      height: size.height,
      card: first == null ? 0 : leastCard(sizes, _controller!, first),
      bottom: cardBelow + MediaQuery.paddingOf(context).bottom,
    );
  }

  Widget _page(BuildContext context, RunningWorkout workout, Size size) {
    final controller = _controller!;
    final motion = _motion!;
    final titles = _titles(context, workout, size);
    final offer = controller.lighter;
    // The large cover comes out as long as no set is logged, and not above the
    // offer to start lighter, which takes its place.
    final first = _seen!.logged.isEmpty && titles.cover > 0 && offer == null
        ? 0
        : 1;
    if (motion.aim < first) motion.jumpTo(first);
    final pick = _pick;
    final rest = _resting();
    _announceBest(rest);
    return Stack(
      fit: StackFit.expand,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ValueListenableBuilder(
              valueListenable: motion.target,
              builder: (context, aim, _) => RunningHeader(
                height: titles.row,
                progress: _progress(workout),
                onFinish: () => askToFinish(context, controller),
                middle: _wayBack(workout, aim, rest),
              ),
            ),
            // A sheet needs the room.
            if (offer != null && pick == null) _offer(offer, size.height),
            Expanded(
              child: WorkoutWindow(
                controller: controller,
                motion: motion,
                workout: workout,
                titles: titles,
                first: first,
                rest: rest,
                pick: pick,
                onPick: _openPick,
                onClosePick: _closePick,
                onOptions: (id) => showOptionsSheet(context, controller, id),
                onOpen: _openExercise,
                onAdd: () => unawaited(_add()),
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
        ValueListenableBuilder(
          valueListenable: motion.target,
          builder: (context, aim, _) {
            if (_awayFrom(workout, aim, rest) != null) {
              _wasAway = true;
              return const SizedBox.shrink();
            }
            return Arrive(
              animate: _wasAway,
              from: const Offset(0.94, 0.94),
              duration: ZMotion.note,
              curve: Curves.easeOut,
              alignment: Alignment.topCenter,
              origin: Offset(0, titles.row / 2),
              child: AnimatedBuilder(
                animation: motion.position,
                builder: (context, _) => TitleOverlay(
                  workout: workout,
                  sizes: titles,
                  now: controller.stores.now,
                  shown: first == 1 ? 1 : motion.position.value.clamp(0, 1),
                ),
              ),
            );
          },
        ),
      ],
    );
  }

  /// With large text the card scrolls, so that the exercises keep most of the
  /// page.
  Widget _offer(Lighter offer, double height) => ConstrainedBox(
    constraints: BoxConstraints(maxHeight: height * 0.4),
    child: SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: ZSize.margin),
      child: LighterCard(
        offer: offer,
        onChoose: (percent) => unawaited(_controller!.chooseLighter(percent)),
      ),
    ),
  );

  /// The next exercise while another one is in the window at [aim].
  SessionExercise? _awayFrom(RunningWorkout workout, int aim, RestTimer? rest) {
    // Not below the large cover at the start.
    if (aim == 0) return null;
    final session = _controller!.session;
    final next = nextExerciseId(
      workout,
      lastSetId: session.restSetId,
      resting: rest != null,
      clockExerciseId: session.cardio?.exerciseId,
    );
    if (next == workout.exercises.elementAtOrNull(aim - 1)?.id) return null;
    return workout.exercises.where((e) => e.id == next).firstOrNull;
  }

  Widget? _wayBack(RunningWorkout workout, int aim, RestTimer? rest) {
    final next = _awayFrom(workout, aim, rest);
    if (next == null) return null;
    final at = workout.exercises.indexOf(next);
    final session = _controller!.session;
    return Arrive(
      from: const Offset(0.72, 1),
      duration: ZMotion.wayBack,
      curve: ZMotion.settle,
      child: WayBack(
        exercise: next,
        up: at < aim - 1,
        now: _controller!.stores.now,
        rest:
            rest != null &&
                exerciseOfRest(workout, session.restSetId) == next.id
            ? rest
            : null,
        onTap: () => _motion!.glideTo(at + 1),
      ),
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
