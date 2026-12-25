import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/profile.dart';
import '../../domain/weight_step.dart';
import '../../domain/wording.dart';
import '../../theme/zenith_tokens.dart';
import '../press.dart';
import 'bar_scene.dart';
import 'fading_edges.dart';
import 'pin_scene.dart';
import 'plate_drawings.dart';
import 'plate_face.dart';
import 'plate_stack.dart';
import 'plates.dart';
import 'solid_motion.dart';
import 'solid_plates.dart';

/// The plates of a bar, a sled or a belt, and a button for each plate size.
///
/// A plate button adds one per side. A tap on a plate of the bar or the belt
/// takes that one off, on the sled the outer one. Both go on from what is on.
class PlatePicker extends StatefulWidget {
  const PlatePicker({
    required this.rig,
    required this.kg,
    required this.unit,
    required this.onChanged,
    this.colours = PlateColours.zenith,
    this.off = const [],
    this.kept,
    this.onPlates,
    this.room = double.infinity,
    super.key,
  });
  final PlateRig rig;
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

  @override
  State<PlatePicker> createState() => _PlatePickerState();
}

class _PlatePickerState extends State<PlatePicker>
    with TickerProviderStateMixin {
  final _numbers = SolidNumbers();
  final _swing = Swing();
  late PlateStack _stack = _newStack();
  late final _motion = SolidMotion(this, () {
    final plates = _stack.step(SolidMotion.share);
    return _swing.step() || plates;
  });

  /// Where the finger is, for a tap on one of the plates.
  Offset? _touch;

  late final AnimationController _drop = AnimationController(
    vsync: this,
    duration: ZMotion.drop,
    value: 1,
  );

  /// The places of the plates that are dropping in.
  var _fresh = <int>{};

  bool get _lying => widget.rig == PlateRig.belt;

  /// The plates as they are, without a movement.
  PlateStack _newStack() {
    final unit = widget.unit;
    final lying = _lying;
    return PlateStack(
      wide: (weight) => SolidPlates.wide(weight, unit, lying: lying),
      room: lying ? PinScene.room : BarScene.room,
    )..show(_load(widget), still: true);
  }

  List<double> _load(PlatePicker of) =>
      plateLoad(of.kg, of.unit, rig: of.rig, off: of.off, kept: of.kept);

  @override
  void didUpdateWidget(PlatePicker old) {
    super.didUpdateWidget(old);
    if (widget.unit != old.unit || widget.rig != old.rig) {
      _stack = _newStack();
      _swing.rest();
      return;
    }
    if (widget.rig == PlateRig.sled) {
      _dropNew(old);
    } else {
      _sort(old);
    }
  }

  void _sort(PlatePicker old) {
    final now = _load(widget);
    if (listEquals(now, _load(old))) return;
    final calm = ZMotion.calm(context);
    _stack.show(now, still: calm);
    if (calm) {
      _motion.redraw();
      return;
    }
    if (_lying) _swing.push();
    _motion.start();
  }

  void _dropNew(PlatePicker old) {
    final before = _load(old);
    final now = _load(widget);
    // By size, as a new plate moves the lighter ones outwards. Of a size, the
    // new ones are the outer ones.
    final added = <int>{};
    for (final size in now.toSet()) {
      final more =
          now.where((plate) => plate == size).length -
          before.where((plate) => plate == size).length;
      final end = now.lastIndexOf(size) + 1;
      for (var place = end - more; place < end; place++) {
        added.add(place);
      }
    }
    if (added.isEmpty) return;
    _fresh = added;
    if (ZMotion.calm(context)) {
      _drop.value = 1;
    } else {
      _drop.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _drop.dispose();
    _motion.dispose();
    _numbers.dispose();
    super.dispose();
  }

  void _send(List<double> plates) {
    // Heaviest inside, as a bar is loaded.
    final load = [...plates]..sort((a, b) => b.compareTo(a));
    final shown = widget.rig.total(load, widget.unit);
    if (shown > heaviestShown) return;
    unawaited(HapticFeedback.lightImpact());
    widget.onPlates?.call(load);
    widget.onChanged(shown / weightIn(1, widget.unit));
  }

  String _caption(List<double> load) {
    if (widget.rig == PlateRig.belt) return 'Your body weight is not included';
    final names = [for (final plate in load) numberText(plate)];
    final bar =
        'bar ${numberText(widget.rig.base(widget.unit))} ${widget.unit.name}';
    final base = widget.rig.base(widget.unit);
    if (shownWeight(widget.kg, widget.unit) < base) {
      return 'Lighter than the ${numberText(base)} ${widget.unit.name} bar';
    }
    if (names.isEmpty) return 'No plates, $bar';
    final last = names.removeLast();
    final listed = names.isEmpty ? last : '${names.join(', ')} and $last';
    return '$listed on each side, $bar';
  }

  /// The height of the drawing. The bar gets smaller, the chain shorter.
  double get _height {
    final room = widget.room - 14 - 54 - 14 - 20;
    return switch (widget.rig) {
      PlateRig.bar => room.clamp(200, BarScene.tallest),
      PlateRig.sled => 160,
      PlateRig.belt => room.clamp(230, PinScene.tallest),
    };
  }

  PickerDrawing _drawing(List<double> load) {
    final plates = SolidPlates(
      stack: _stack,
      unit: widget.unit,
      colours: widget.colours,
      numbers: _numbers,
      lying: _lying,
    );
    return switch (widget.rig) {
      PlateRig.bar => BarScene(plates, repaint: _motion),
      PlateRig.belt => PinScene(
        plates,
        _swing,
        height: _height,
        repaint: _motion,
      ),
      PlateRig.sled => SledDrawing(
        PlatesShown(
          load: load,
          unit: widget.unit,
          colours: widget.colours,
          fresh: _fresh,
          drop: _drop,
        ),
      ),
    };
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
        _ => place,
      };
      if (hit == null || hit >= load.length) return;
      place = hit;
    }
    _send([...load]..removeAt(place));
  }

  Widget _picture(List<double> load) {
    final drawing = _drawing(load);
    final paint = RepaintBoundary(
      child: CustomPaint(size: Size.infinite, painter: drawing),
    );
    return SizedBox(
      height: _height,
      child: LayoutBuilder(
        builder: (context, room) => Listener(
          onPointerDown: (down) => _touch = down.localPosition,
          // A tap comes before the microtask.
          onPointerUp: (_) => scheduleMicrotask(() => _touch = null),
          onPointerCancel: (_) => _touch = null,
          child: ZTap(
            label: _lying
                ? 'Take the last plate off'
                : 'Take the outer plates off',
            value: weightText(widget.kg, widget.unit),
            corner: ZSize.fieldCorner,
            onTap: load.isEmpty
                ? null
                : () => _takeOff(load, drawing, room.biggest),
            child: _lying ? FadingEdges(child: paint) : paint,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final z = context.z;
    final load = _load(widget);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _picture(load),
        const SizedBox(height: 14),
        _buttons(load),
        // The sled has no bar to name.
        if (widget.rig != PlateRig.sled) ...[
          const SizedBox(height: 14),
          Text(
            _caption(load),
            textAlign: TextAlign.center,
            style: ZText.small.copyWith(color: z.inkSoft),
          ),
        ],
      ],
    );
  }

  /// In one row while each button is wide enough, else in two.
  Widget _buttons(List<double> load) => LayoutBuilder(
    builder: (context, room) {
      final sizes = [
        for (final size in plateSizes(widget.unit))
          if (!widget.off.contains(size)) size,
      ];
      final count = sizes.length;
      final one = count * 48 + (count - 1) * 8 <= room.maxWidth;
      final top = one ? count : (count + 1) ~/ 2;
      final few = one && count < 5;
      final gap = one ? 8.0 : 10.0;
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
    final what = widget.rig == PlateRig.belt ? 'a' : 'two';
    final noun = widget.rig == PlateRig.belt ? 'plate' : 'plates';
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
