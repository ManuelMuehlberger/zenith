import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../domain/exercise.dart';
import '../../domain/plan.dart';
import '../../domain/plate_machine.dart';
import '../../domain/profile.dart';
import '../../domain/session.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/close_layer.dart';
import '../../ui/haptics.dart';
import '../../ui/press.dart';
import '../../ui/training.dart';
import 'face_context.dart';
import 'running_controller.dart';

/// The repetitions offered as a grid. They go as far as those of a plan, more
/// goes through the field.
const _gridReps = 50;

/// Dragged down this share of its height, or flicked faster than this and at
/// least this far, the sheet closes. Less was often not meant.
const _closeShare = 1 / 3;
const _closeSpeed = 900.0;
const _closeWay = 48.0;

/// And it goes this much further down than sideways.
const _closeSteepness = 1.5;

/// The sheet of the workout page. It leaves the card above in use, so it is
/// not a modal one. "Done", a tap outside, a swipe down and back close it.
class ValuePanel extends StatelessWidget {
  const ValuePanel({
    required this.controller,
    required this.pick,
    required this.onClose,
    super.key,
  });
  final RunningController controller;
  final ValuePick pick;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final z = context.z;
    final shown = CloseLayerShown.of(context);
    return AnimatedBuilder(
      animation: shown,
      builder: (context, child) => FractionalTranslation(
        translation: Offset(0, 1 - shown.value),
        child: child,
      ),
      child: _PullToClose(
        onClose: onClose,
        // The sheet is drawn once and then only moved.
        child: RepaintBoundary(
          child: Semantics(
            scopesRoute: true,
            explicitChildNodes: true,
            child: Material(
              color: z.card,
              elevation: 12,
              shadowColor: z.shadow,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(ZSize.cardCorner),
              ),
              child: _content(context),
            ),
          ),
        ),
      ),
    );
  }

  /// A tall picker scrolls in the room there is, while minus, "Done" and plus
  /// stay.
  Widget _content(BuildContext context) => Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom + 16),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Grabber(onTap: onClose),
        Flexible(
          child: ListenableBuilder(
            listenable: controller.drafts,
            builder: (context, _) => _values(context),
          ),
        ),
      ],
    ),
  );

  Widget _values(BuildContext context) {
    final set = controller.setOf(pick.exerciseId, pick.setId);
    final exercise = controller.exercise(pick.exerciseId);
    if (set == null || exercise == null) return const SizedBox.shrink();
    return switch (pick.kind) {
      ValueKind.weight => _Weight(
        controller: controller,
        exercise: exercise,
        set: set,
        onDone: onClose,
      ),
      ValueKind.reps => _repsGrid(set),
      ValueKind.level => _Level(
        key: ValueKey(set.id),
        controller: controller,
        exercise: exercise,
        set: set,
        onDone: onClose,
      ),
    };
  }

  /// A tap picks and closes.
  Widget _repsGrid(SessionSet set) => ZNumberGrid(
    key: ValueKey((pick.setId, pick.kind)),
    count: _gridReps,
    chosen: controller.entryOf(set).reps,
    noun: 'rep',
    onPick: (reps) {
      unawaited(Haptics.lightImpact());
      controller.enter(
        pick.exerciseId,
        set,
        SetEntry.strength(reps: reps, kg: controller.entryOf(set).kg),
      );
      onClose();
    },
  );
}

/// The knob of the level, and below it minus, "Done" and plus. A change counts
/// at once and leaves the sheet open.
class _Level extends StatelessWidget {
  const _Level({
    required this.controller,
    required this.exercise,
    required this.set,
    required this.onDone,
    super.key,
  });
  final RunningController controller;
  final SessionExercise exercise;
  final SessionSet set;
  final VoidCallback onDone;

  void _change(int level) => controller.change(
    set,
    SetEntry.cardio(seconds: controller.entryOf(set).seconds, level: level),
  );

  @override
  Widget build(BuildContext context) {
    final level = controller.cardioEntryOf(exercise, set).level;
    final highest = controller.highestLevel;
    return ZPickerFrame(
      lessLabel: 'Lower level',
      moreLabel: 'Higher level',
      onLess: level <= 1 ? null : () => _change(level - 1),
      onMore: level >= highest ? null : () => _change(level + 1),
      onDone: onDone,
      picker: (room) => ZLevelKnob(
        level: level,
        highest: highest,
        onChanged: _change,
        room: room,
      ),
    );
  }
}

/// The sheet follows a finger that pulls it down and closes after a clear pull.
/// What scrolls or turns in it takes its drags itself.
class _PullToClose extends StatefulWidget {
  const _PullToClose({required this.onClose, required this.child});
  final VoidCallback onClose;
  final Widget child;

  @override
  State<_PullToClose> createState() => _PullToCloseState();
}

class _PullToCloseState extends State<_PullToClose> {
  var _down = Offset.zero;
  var _last = Offset.zero;
  var _from = 0.0;
  var _pulled = 0.0;
  var _held = false;

  void _end(double velocity) {
    final way = _last - _down;
    final clear =
        way.dy >= _closeSteepness * way.dx.abs() &&
        (_pulled >= context.size!.height * _closeShare ||
            velocity > _closeSpeed && _pulled >= _closeWay);
    // Closing, it leaves from where it is.
    if (clear) return widget.onClose();
    _back();
  }

  void _back() => setState(() {
    _held = false;
    _pulled = 0;
  });

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    excludeFromSemantics: true,
    onVerticalDragDown: (details) => _down = details.globalPosition,
    onVerticalDragStart: (details) {
      _held = true;
      _from = details.globalPosition.dy;
      _last = details.globalPosition;
    },
    onVerticalDragUpdate: (details) => setState(() {
      _last = details.globalPosition;
      _pulled = max(0, _last.dy - _from);
    }),
    onVerticalDragEnd: (details) => _end(details.primaryVelocity ?? 0),
    onVerticalDragCancel: _back,
    child: TweenAnimationBuilder(
      tween: Tween<double>(end: _pulled),
      duration: _held || ZMotion.calm(context) ? Duration.zero : ZMotion.sheet,
      curve: ZMotion.settle,
      builder: (context, y, child) =>
          Transform.translate(offset: Offset(0, y), child: child),
      child: widget.child,
    ),
  );
}

/// The picker of the equipment, and below it minus, "Done" and plus.
class _Weight extends StatelessWidget {
  const _Weight({
    required this.controller,
    required this.exercise,
    required this.set,
    required this.onDone,
  });
  final RunningController controller;
  final SessionExercise exercise;
  final SessionSet set;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) => ZWeightFrame(
    equipment: exercise.exercise.equipment,
    kg: controller.entryOf(set).kg,
    unit: controller.unit,
    dumbbells: controller.dumbbells,
    onChanged: _change,
    // What was tapped onto the bar no longer says the weight.
    onStep: () => _keepPlates(null),
    onDone: onDone,
    picker: (room) => _picker(context, room),
  );

  /// The plates of the exercise are those of the set that is up.
  bool get _ahead => controller.isAhead(exercise.id, set);

  void _keepPlates(List<double>? plates) {
    if (!_ahead) controller.keepPlates(exercise.id, plates);
  }

  void _change(double kg) => controller.enter(
    exercise.id,
    set,
    SetEntry.strength(reps: controller.entryOf(set).reps, kg: kg),
  );

  Widget _picker(BuildContext context, double room) {
    // The workout holds the exercise as it was when it was added.
    final info =
        controller.stores.exercises.byId(exercise.exercise.id) ??
        exercise.exercise;
    final profile = controller.stores.profile.profile;
    final unit = controller.unit;
    return ZWeightPicker(
      equipment: info.equipment,
      kg: controller.entryOf(set).kg,
      unit: unit,
      onChanged: _change,
      loadsPlates: info.loadsPlates,
      machine: plateMachineOf(info.id),
      onLoadsPlates: info.equipment == Equipment.machine
          ? (value) => unawaited(controller.setLoadsPlates(info.id, value))
          : null,
      colours: profile?.plateColours ?? PlateColours.zenith,
      platesOff:
          (unit == WeightUnit.kg
              ? profile?.platesOffKg
              : profile?.platesOffLb) ??
          const [],
      plates: _ahead ? null : controller.session.platesOf(exercise.id),
      onPlates: _keepPlates,
      dumbbells: controller.dumbbells,
      onDumbbells: () => unawaited(
        showDumbbellSizesSheet(
          context,
          dumbbells: controller.dumbbells,
          unit: unit,
          onChanged: (next) => unawaited(controller.setDumbbells(next)),
        ),
      ),
      room: room,
    );
  }
}

/// The grabber, which also closes the sheet.
class _Grabber extends StatelessWidget {
  const _Grabber({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ZTap(
    label: 'Close',
    corner: ZSize.iconCorner,
    onTap: onTap,
    child: SizedBox(
      height: ZSize.touch,
      child: Align(
        alignment: const Alignment(0, -0.5),
        child: Container(
          width: 40,
          height: 4,
          decoration: BoxDecoration(
            color: context.z.grabber,
            borderRadius: const BorderRadius.all(Radius.circular(2)),
          ),
        ),
      ),
    ),
  );
}
