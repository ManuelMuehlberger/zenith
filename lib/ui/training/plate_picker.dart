import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/profile.dart';
import '../../domain/weight_step.dart';
import '../../domain/wording.dart';
import '../../theme/zenith_tokens.dart';
import '../press.dart';
import 'plate_drawings.dart';
import 'plate_face.dart';
import 'plates.dart';

/// The plates of a bar, a sled or a belt, and a button for each plate size.
///
/// A plate button adds one per side, a tap on the drawing takes the outer one
/// off. Both go on from what is on.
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
    super.key,
  });
  final PlateRig rig;
  final double kg;
  final WeightUnit unit;
  final ValueChanged<double> onChanged;
  final PlateColours colours;

  /// The sizes that are not offered.
  final List<double> off;

  /// The plates as they were tapped.
  final List<double>? kept;

  /// Takes the plates of every tap, before [onChanged] takes their weight.
  final ValueChanged<List<double>>? onPlates;

  @override
  State<PlatePicker> createState() => _PlatePickerState();
}

class _PlatePickerState extends State<PlatePicker>
    with SingleTickerProviderStateMixin {
  late final AnimationController _drop = AnimationController(
    vsync: this,
    duration: ZMotion.drop,
    value: 1,
  );

  /// The places of the plates that are dropping in.
  var _fresh = <int>{};

  List<double> _load(PlatePicker of) =>
      plateLoad(of.kg, of.unit, rig: of.rig, off: of.off, kept: of.kept);

  @override
  void didUpdateWidget(PlatePicker old) {
    super.didUpdateWidget(old);
    if (widget.unit != old.unit || widget.rig != old.rig) return;
    final before = _load(old);
    final now = _load(widget);
    final added = {
      for (var i = 0; i < now.length; i++)
        if (i >= before.length || before[i] != now[i]) i,
    };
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
    super.dispose();
  }

  void _send(List<double> load) {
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
    if (names.isEmpty) return 'No plates, $bar';
    final last = names.removeLast();
    final listed = names.isEmpty ? last : '${names.join(', ')} and $last';
    return '$listed on each side, $bar';
  }

  PickerDrawing _drawing(PlatesShown plates) => switch (widget.rig) {
    PlateRig.bar => BarDrawing(plates),
    PlateRig.sled => SledDrawing(plates),
    PlateRig.belt => BeltDrawing(plates),
  };

  @override
  Widget build(BuildContext context) {
    final z = context.z;
    final load = _load(widget);
    final drawing = _drawing(
      PlatesShown(
        load: load,
        unit: widget.unit,
        colours: widget.colours,
        fresh: _fresh,
        drop: _drop,
        hole: z.card,
      ),
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ZTap(
          label: widget.rig == PlateRig.belt
              ? 'Take the last plate off'
              : 'Take the outer plates off',
          value: weightText(widget.kg, widget.unit),
          corner: ZSize.fieldCorner,
          onTap: load.isEmpty
              ? null
              : () => _send(load.sublist(0, load.length - 1)),
          child: RepaintBoundary(
            child: CustomPaint(
              size: Size(double.infinity, drawing.height),
              painter: drawing,
            ),
          ),
        ),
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

  Widget _buttons(List<double> load) {
    final sizes = [
      for (final size in plateSizes(widget.unit))
        if (!widget.off.contains(size)) size,
    ];
    final few = sizes.length < 5;
    final what = widget.rig == PlateRig.belt ? 'a' : 'two';
    final noun = widget.rig == PlateRig.belt ? 'plate' : 'plates';
    return Row(
      mainAxisAlignment: few
          ? MainAxisAlignment.center
          : MainAxisAlignment.spaceBetween,
      spacing: few ? 6 : 2,
      children: [
        for (final size in sizes)
          Flexible(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 54),
              child: AspectRatio(
                aspectRatio: 1,
                child: ZTap(
                  label:
                      'Add $what ${numberText(size)} ${widget.unit.name} $noun',
                  corner: 27,
                  onTap: () => _send([...load, size]),
                  child: FittedBox(
                    child: PlateFace(
                      weight: size,
                      unit: widget.unit,
                      colours: widget.colours,
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
