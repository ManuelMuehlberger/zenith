import 'dart:async';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/exercise.dart';
import '../../domain/plan.dart';
import '../../domain/plate_machine.dart';
import '../../domain/profile.dart';
import '../../domain/session.dart';
import '../../domain/weight_step.dart';
import '../../domain/wording.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/controls.dart';
import '../../ui/icons.dart';
import '../../ui/press.dart';
import '../../ui/training.dart';
import 'card_sizes.dart';
import 'close_layer.dart';
import 'face_context.dart';
import 'running_controller.dart';
import 'step_button.dart';

/// The repetitions and levels offered as a grid. Reps go as far as those of a
/// plan, more goes through the field.
const _gridReps = 50;
const _gridLevels = 10;
const _gridColumns = 5;

/// The height of a number of the grid with the gap below it.
const _rowGap = 8.0;
const _rowStride = smallFieldHeight + _rowGap;

/// The rows that show before the grid scrolls, as many as 15 numbers need.
const _gridRows = 3;

/// How much of the next row shows, so that it is seen that there is more. Less
/// than [_leastPeek] looks like a gap, more than [_mostPeek] like a whole row.
const _peek = 20.0;
const _leastPeek = 16.0;
const _mostPeek = 48.0;
const _fairPeek = 40.0;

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
      ValueKind.reps => _grid(
        count: _gridReps,
        chosen: controller.entryOf(set).reps,
        noun: 'rep',
        onPick: (reps) => controller.change(
          set,
          SetEntry.strength(reps: reps, kg: controller.entryOf(set).kg),
        ),
      ),
      ValueKind.level => _grid(
        count: _gridLevels,
        chosen: controller.cardioEntryOf(exercise, set).level,
        noun: 'level',
        onPick: (level) => controller.change(
          set,
          SetEntry.cardio(
            seconds: controller.entryOf(set).seconds,
            level: level,
          ),
        ),
      ),
    };
  }

  /// 1 to [count], a tap picks and closes.
  Widget _grid({
    required int count,
    required int chosen,
    required String noun,
    required ValueChanged<int> onPick,
  }) => _Grid(
    key: ValueKey((pick.setId, pick.kind)),
    count: count,
    chosen: chosen,
    noun: noun,
    onPick: (n) {
      unawaited(HapticFeedback.lightImpact());
      onPick(n);
      onClose();
    },
  );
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

/// The numbers in rows of five. More than three rows scroll, opened where the
/// chosen one shows.
class _Grid extends StatefulWidget {
  const _Grid({
    required this.count,
    required this.chosen,
    required this.noun,
    required this.onPick,
    super.key,
  });
  final int count;
  final int chosen;
  final String noun;
  final ValueChanged<int> onPick;

  @override
  State<_Grid> createState() => _GridState();
}

class _GridState extends State<_Grid> {
  ScrollController? _scroll;

  int get _rows => (widget.count / _gridColumns).ceil();
  double get _height => _rows * _rowStride - _rowGap;

  /// The height in [room] that shows whole rows and a cut one.
  double _view(double room) {
    final most = min(room, _gridRows * _rowStride + _peek);
    if (_height <= most) return _height;
    final cut = most % _rowStride;
    if (cut >= _leastPeek && cut <= _mostPeek) return most;
    final less = most - cut + _fairPeek - (cut < _leastPeek ? _rowStride : 0);
    return less > _fairPeek ? less : most;
  }

  /// The first rows as they are, a later number in the middle.
  double _openAt(double view) {
    final row = ((widget.chosen - 1) ~/ _gridColumns).clamp(0, _rows - 1);
    final top = row * _rowStride;
    if (top + smallFieldHeight <= view) return 0;
    return (top + (smallFieldHeight - view) / 2).clamp(0, _height - view);
  }

  @override
  void dispose() {
    _scroll?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, room) {
      final view = _view(room.maxHeight);
      _scroll ??= ScrollController(initialScrollOffset: _openAt(view));
      return SizedBox(
        height: view,
        child: SingleChildScrollView(
          controller: _scroll,
          padding: const EdgeInsets.symmetric(horizontal: ZSize.margin),
          child: _numbers(),
        ),
      );
    },
  );

  Widget _numbers() => Column(
    spacing: _rowGap,
    children: [
      for (var row = 0; row < widget.count; row += _gridColumns)
        Row(
          spacing: _rowGap,
          children: [
            for (var n = row + 1; n <= row + _gridColumns; n++)
              Expanded(child: _cell(n)),
          ],
        ),
    ],
  );

  Widget _cell(int n) => _Cell(
    number: n,
    label: widget.noun == 'level' ? 'Level $n' : countText(n, widget.noun),
    selected: n == widget.chosen,
    onTap: () => widget.onPick(n),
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

  /// In the shown unit.
  double get _least =>
      leastWeight(exercise.exercise.equipment, controller.unit);

  /// [next] in kg.
  void _change(double next) => controller.change(
    set,
    SetEntry.strength(
      reps: controller.entryOf(set).reps,
      kg: next.clamp(
        _least / weightIn(1, controller.unit),
        heaviestShown / weightIn(1, controller.unit),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Flexible(
        child: LayoutBuilder(
          builder: (context, room) => SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: _picker(context, room.maxHeight),
          ),
        ),
      ),
      const SizedBox(height: 16),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: ZSize.margin),
        child: _buttons(),
      ),
    ],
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
      plates: controller.session.platesOf(exercise.id),
      onPlates: (plates) => controller.keepPlates(exercise.id, plates),
      dumbbells: controller.dumbbells,
      onDumbbells: () => showDumbbellSizesSheet(
        context,
        dumbbells: controller.dumbbells,
        unit: unit,
        onChanged: (next) => unawaited(controller.setDumbbells(next)),
      ),
      room: room,
    );
  }

  Widget _buttons() {
    final unit = controller.unit;
    final shown = shownWeight(controller.entryOf(set).kg, unit);
    final grid = weightGrid(
      exercise.exercise.equipment,
      unit,
      dumbbells: controller.dumbbells,
    );
    // What was tapped onto the bar no longer says the weight.
    void step(int way) {
      controller.keepPlates(exercise.id, null);
      _change(grid.next(shown, way) / weightIn(1, unit));
    }

    return Row(
      spacing: 8,
      children: [
        StepButton(
          icon: ZIcon.less,
          label: 'Less weight',
          size: ZSize.button,
          onStep: shown <= _least ? null : () => step(-1),
        ),
        Expanded(
          child: ZButton('Done', kind: ZButtonKind.second, onPressed: onDone),
        ),
        StepButton(
          icon: ZIcon.add,
          label: 'More weight',
          size: ZSize.button,
          onStep: shown >= heaviestShown ? null : () => step(1),
        ),
      ],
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

class _Cell extends StatelessWidget {
  const _Cell({
    required this.number,
    required this.label,
    required this.selected,
    required this.onTap,
  });
  final int number;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final z = context.z;
    return ZTap(
      label: label,
      selected: selected,
      corner: ZSize.trainingCorner,
      onTap: onTap,
      child: Container(
        height: smallFieldHeight,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? z.accent : z.fill,
          borderRadius: const BorderRadius.all(
            Radius.circular(ZSize.trainingCorner),
          ),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            '$number',
            style: ZText.heading.copyWith(color: selected ? z.onAccent : z.ink),
          ),
        ),
      ),
    );
  }
}
