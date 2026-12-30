import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/plate_machine.dart';
import '../../domain/profile.dart';
import '../../domain/weight_step.dart';
import '../../domain/wording.dart';
import '../../theme/palettes.dart';
import '../../theme/zenith_tokens.dart';
import '../close_layer.dart';
import '../haptics.dart';
import '../press.dart';
import 'bar_scene.dart';
import 'choice_pill.dart';
import 'drawing_room.dart';
import 'fading_edges.dart';
import 'machines/lock_motion.dart';
import 'machines/machine_kit.dart';
import 'machines/machine_scene.dart';
import 'pin_scene.dart';
import 'plate_drawings.dart';
import 'plate_face.dart';
import 'plate_stack.dart';
import 'plates.dart';
import 'solid_motion.dart';
import 'solid_plates.dart';

/// The lowest drawings. A machine and a bar get smaller as a whole, a belt
/// loses its chain and keeps its foot.
const _lowestMachine = 72.0;
const _lowestBar = 110.0;
const _lowestBelt = 180.0;

/// The plates of a bar, a machine or a belt, and a button for each plate size.
///
/// A plate button adds one per side. A tap on a plate takes that one off. Both
/// go on from what is on.
class PlatePicker extends StatefulWidget {
  const PlatePicker({
    required this.rig,
    required this.kg,
    required this.unit,
    required this.onChanged,
    this.machine = PlateMachine.arm,
    this.colours = PlateColours.zenith,
    this.off = const [],
    this.kept,
    this.onPlates,
    this.room = double.infinity,
    this.above,
    super.key,
  });
  final PlateRig rig;

  /// What is drawn for a machine and for a bar with one end on the floor.
  final PlateMachine machine;
  final double kg;
  final WeightUnit unit;
  final ValueChanged<double> onChanged;
  final PlateColours colours;

  /// The sizes that are not offered.
  final List<double> off;

  /// The plates that were tapped, heaviest first.
  final List<double>? kept;

  /// Takes the plates of every tap, before [onChanged] takes their weight.
  final ValueChanged<List<double>>? onPlates;

  /// The height there is for the picker.
  final double room;

  /// What stands above the drawing and takes its share of [room].
  final Widget? above;

  @override
  State<PlatePicker> createState() => _PlatePickerState();
}

class _PlatePickerState extends State<PlatePicker>
    with SingleTickerProviderStateMixin {
  final _numbers = SolidNumbers();
  final _swing = Swing();
  final _lock = LockMotion();
  final _arrival = ArrivalWait();
  late PlateStack _stack = _newStack();
  late final _motion = SolidMotion(this, () {
    final plates = _stack.step(SolidMotion.share);
    final swing = _swing.step();
    return _lock.step() || swing || plates;
  });

  /// Where the finger is, for a tap on one of the plates.
  Offset? _touch;

  /// Whether the machine is loaded on one side. Told by the plates that were
  /// tapped, as nothing else remembers it.
  late var _oneSide = _keptOnOneSide;
  var _shown = false;

  bool get _keptOnOneSide {
    final kept = widget.kept ?? const [];
    return _asksForSides &&
        kept.isNotEmpty &&
        _weighs(kept, PlateRig.oneSide, widget);
  }

  static bool _weighs(List<double> load, PlateRig rig, PlatePicker of) =>
      (rig.total(load, of.unit) - shownWeight(of.kg, of.unit)).abs() < 1e-6;

  /// The bar of a Smith machine always takes plates on both ends.
  bool get _asksForSides =>
      widget.rig == PlateRig.machine && widget.machine != PlateMachine.smith;

  PlateRig get _rig =>
      _asksForSides && _oneSide ? PlateRig.oneSide : widget.rig;

  bool get _lying => widget.rig == PlateRig.belt;

  MachineModel? get _model => switch (widget.rig) {
    PlateRig.bar || PlateRig.belt => null,
    _ => modelOf(widget.machine, context.art.pickers),
  };

  /// The plates as they are, without a movement.
  PlateStack _newStack() {
    final unit = widget.unit;
    final lying = _lying;
    return PlateStack(
      wide: (weight) => SolidPlates.wide(weight, unit, lying: lying),
      room: _model?.peg.room ?? (lying ? PinScene.room : BarScene.room),
    )..show(_load(widget), still: true);
  }

  List<double> _load(PlatePicker of) =>
      plateLoad(of.kg, of.unit, rig: _rig, off: of.off, kept: of.kept);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_shown) return;
    _shown = true;
    _comeToRest();
  }

  /// A machine is seen going into its lock, once the sheet is up.
  void _comeToRest() {
    _arrival.stop();
    _lock.rest();
    if (_model == null || ZMotion.calm(context)) return;
    _lock.open();
    _arrival.start(context, _motion.start);
  }

  @override
  void didUpdateWidget(PlatePicker old) {
    super.didUpdateWidget(old);
    if (widget.unit != old.unit ||
        widget.rig != old.rig ||
        widget.machine != old.machine) {
      _oneSide = _keptOnOneSide;
      _stack = _newStack();
      _swing.rest();
      _comeToRest();
      return;
    }
    _sort(_load(old));
  }

  /// Moves the plates from [before] to where they are now.
  void _sort(List<double> before) {
    final now = _load(widget);
    if (listEquals(now, before)) return;
    final calm = ZMotion.calm(context);
    _stack.show(now, still: calm);
    if (calm) {
      _motion.redraw();
      return;
    }
    if (_lying) _swing.push();
    if (_model != null) _lock.push(off: _sum(now) < _sum(before));
    _motion.start();
  }

  static double _sum(List<double> load) =>
      load.fold(0, (sum, plate) => sum + plate);

  @override
  void dispose() {
    _arrival.stop();
    _motion.dispose();
    _numbers.dispose();
    super.dispose();
  }

  /// The plates stay, as they are what is seen on the machine. A weight that
  /// they do not make stays instead.
  void _loadOneSide(bool one) {
    if (one == _oneSide) return;
    final load = _load(widget);
    final stays = load.isNotEmpty && _weighs(load, _rig, widget);
    setState(() => _oneSide = one);
    if (stays) {
      _send(load);
    } else {
      _sort(load);
    }
  }

  void _send(List<double> plates) {
    // Heaviest inside, as a bar is loaded.
    final load = [...plates]..sort((a, b) => b.compareTo(a));
    final shown = _rig.total(load, widget.unit);
    if (shown > heaviestShown) return;
    unawaited(Haptics.lightImpact());
    widget.onPlates?.call(load);
    widget.onChanged(shown / weightIn(1, widget.unit));
  }

  String _caption(List<double> load) {
    if (_lying) return 'Your body weight is not included';
    final unit = widget.unit;
    final base = _rig.base(unit);
    final named = '${numberText(base)} ${unit.name}';
    final bar = _rig.hasBar ? 'bar $named' : 'bar not counted';
    if (_otherBar case final other?) return 'No plates, bar $other';
    if (shownWeight(widget.kg, unit) < base) {
      return 'Lighter than the $named bar';
    }
    if (load.isEmpty) return 'No plates, $bar';
    final names = [for (final plate in load) numberText(plate)];
    final last = names.removeLast();
    final listed = names.isEmpty ? last : '${names.join(', ')} and $last';
    final where = _rig == PlateRig.oneEnd ? 'on the end' : 'on each side';
    return '$listed $where, $bar';
  }

  /// The empty bar of the other unit, when the weight is exactly that. It was
  /// used as it is, so it is not called too light.
  String? get _otherBar {
    if (!_rig.hasBar) return null;
    final other = widget.unit == WeightUnit.kg ? WeightUnit.lb : WeightUnit.kg;
    final bar = _rig.base(other);
    if ((weightIn(widget.kg, other) - bar).abs() > 1e-6) return null;
    return '${numberText(bar)} ${other.name}';
  }

  /// The least and the most height of the drawing.
  (double, double) get _heights {
    if (_model case final model?) return (_lowestMachine, model.high);
    return _lying
        ? (_lowestBelt, PinScene.tallest)
        : (_lowestBar, BarScene.tallest);
  }

  PickerDrawing _drawing(double height) {
    final plates = SolidPlates(
      stack: _stack,
      unit: widget.unit,
      colours: widget.colours,
      numbers: _numbers,
      lying: _lying,
      tones: context.art.pickers,
    );
    if (_model case final model?) {
      return MachineScene(
        model,
        plates,
        _lock,
        bothSides: _rig.sides == 2,
        repaint: _motion,
      );
    }
    return _lying
        ? PinScene(plates, _swing, height: height, repaint: _motion)
        : BarScene(plates, repaint: _motion);
  }

  /// Takes off the plate that was touched. A keyboard and a screen reader
  /// touch none, they take the outer one.
  void _takeOff(List<double> load, PickerDrawing drawing, Size size) {
    final touch = _touch;
    _touch = null;
    var place = load.length - 1;
    if (touch != null) {
      final at = drawing.inside(touch, size);
      final hit = switch (drawing) {
        final BarScene scene => scene.plateAt(at),
        final PinScene scene => scene.plateAt(at),
        final MachineScene scene => scene.plateAt(at),
        _ => place,
      };
      if (hit == null || hit >= load.length) return;
      place = hit;
    }
    _send([...load]..removeAt(place));
  }

  Widget _picture(List<double> load) => LayoutBuilder(
    builder: (context, room) {
      final drawing = _drawing(room.maxHeight);
      final goesOn = _model?.goesOn ?? false;
      final paint = RepaintBoundary(
        child: CustomPaint(size: Size.infinite, painter: drawing),
      );
      return Listener(
        onPointerDown: (down) => _touch = down.localPosition,
        // A tap comes before the microtask.
        onPointerUp: (_) => scheduleMicrotask(() => _touch = null),
        onPointerCancel: (_) => _touch = null,
        child: ZTap(
          label: _rig.sides == 1
              ? 'Take the last plate off'
              : 'Take the outer plates off',
          value: weightText(widget.kg, widget.unit),
          corner: ZSize.fieldCorner,
          onTap: load.isEmpty
              ? null
              : () => _takeOff(load, drawing, room.biggest),
          child: _lying || goesOn
              ? FadingEdges(below: goesOn, child: paint)
              : paint,
        ),
      );
    },
  );

  @override
  Widget build(BuildContext context) {
    final load = _load(widget);
    final (least, most) = _heights;
    return DrawingRoom(
      room: widget.room,
      least: least,
      most: most,
      above: widget.above,
      endsInControl: _asksForSides,
      drawing: _picture(load),
      below: _controls(load),
    );
  }

  Widget _controls(List<double> load) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const SizedBox(height: 14),
      _buttons(load),
      const SizedBox(height: 14),
      if (_asksForSides)
        Row(
          spacing: 8,
          children: [
            for (final one in const [false, true])
              Expanded(
                child: ChoicePill(
                  one ? 'One side' : 'Both sides',
                  chosen: one == _oneSide,
                  onTap: () => _loadOneSide(one),
                ),
              ),
          ],
        )
      else
        Text(
          _caption(load),
          textAlign: TextAlign.center,
          style: ZText.small.copyWith(color: context.z.inkSoft),
        ),
    ],
  );

  /// In one row while each button is wide enough, else in two.
  Widget _buttons(List<double> load) => LayoutBuilder(
    builder: (context, room) {
      final sizes = [
        for (final size in plateSizes(widget.unit))
          if (!widget.off.contains(size)) size,
      ];
      final count = sizes.length;
      final one = count * 48 + (count - 1) * 6 <= room.maxWidth;
      final top = one ? count : (count + 1) ~/ 2;
      final few = one && count < 5;
      // One row moves closer together before it breaks into two.
      final gap = one
          ? min(8.0, (room.maxWidth - count * 48) / (count - 1))
          : 10.0;
      final side = min(54.0, (room.maxWidth - (top - 1) * gap) / top);
      Widget row(List<double> of) => Row(
        mainAxisAlignment: one && !few
            ? MainAxisAlignment.spaceBetween
            : MainAxisAlignment.center,
        spacing: one && !few ? 0 : gap,
        children: [
          for (final size in of)
            SizedBox.square(dimension: side, child: _button(load, size)),
        ],
      );
      return Column(
        mainAxisSize: MainAxisSize.min,
        spacing: gap,
        children: [
          row(sizes.sublist(0, top)),
          if (!one) row(sizes.sublist(top)),
        ],
      );
    },
  );

  Widget _button(List<double> load, double size) {
    final what = _rig.sides == 1 ? 'a' : 'two';
    final noun = _rig.sides == 1 ? 'plate' : 'plates';
    return ZTap(
      label: 'Add $what ${numberText(size)} ${widget.unit.name} $noun',
      corner: 27,
      onTap: () => _send([...load, size]),
      child: FittedBox(
        child: PlateFace(
          weight: size,
          unit: widget.unit,
          colours: widget.colours,
        ),
      ),
    );
  }
}
