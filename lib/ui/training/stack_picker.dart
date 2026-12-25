import 'dart:async';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/exercise.dart';
import '../../domain/profile.dart';
import '../../domain/weight_step.dart';
import '../../domain/wording.dart';
import '../../theme/zenith_tokens.dart';
import '../press.dart';
import 'fading_edges.dart';
import 'solid_motion.dart';
import 'solid_plates.dart';
import 'stack_scene.dart';

const _tallest = 340.0;
const _shortest = 190.0;

/// What stands below the stack: the small weights and the hint.
const _below = 14 + ZSize.touch + 14 + 24;

/// The weight stack of a machine or cable, close to its pin: swipe the plates
/// past it or tap one. Small weights come on top.
class StackPicker extends StatefulWidget {
  const StackPicker({
    required this.equipment,
    required this.kg,
    required this.unit,
    required this.onChanged,
    this.room = double.infinity,
    super.key,
  });
  final Equipment equipment;
  final double kg;
  final WeightUnit unit;
  final ValueChanged<double> onChanged;

  /// The height there is for the picker. Below the shortest stack it scrolls.
  final double room;

  @override
  State<StackPicker> createState() => _StackPickerState();
}

class _StackPickerState extends State<StackPicker>
    with SingleTickerProviderStateMixin {
  /// The small weight that was chosen last.
  var _extra = 0.0;

  final _numbers = SolidNumbers();
  final _drag = PlaceDrag(StackScene.pitch);
  late final _stackMotion = StackMotion(_pinned);
  late final _motion = SolidMotion(
    this,
    () => _stackMotion.step(SolidMotion.share),
  );

  double get _shown => shownWeight(widget.kg, widget.unit);
  double get _step => weightGrid(widget.equipment, widget.unit).step;
  List<double> get _extras =>
      widget.unit == WeightUnit.kg ? const [0, 1.25, 2.5] : const [0, 2.5, 5];

  bool _whole(double weight) =>
      (weight / _step - (weight / _step).round()).abs() < 1e-6;

  /// The small weight on top of the pinned plates, or null for a weight that
  /// the stack does not make.
  double? get _added {
    for (final extra in [_extra, ..._extras]) {
      if (extra <= _shown && _whole(_shown - extra)) return extra;
    }
    return null;
  }

  /// The weight of the plates above the pin.
  double get _base {
    final added = _added;
    return added == null ? (_shown / _step).floor() * _step : _shown - added;
  }

  /// The place of the pinned plate, -1 for none.
  int get _pinned => (_base / _step).round() - 1;

  /// The place above what is shown: the next one down from it is lighter. A
  /// weight that the stack does not make lies between two plates.
  int get _under => _added == null ? _pinned + 1 : _pinned;

  /// The weight with the pin at [place], -1 for above the first plate.
  double _at(int place) =>
      (place.clamp(-1, _count - 1) + 1) * _step + (_added ?? 0);

  int get _count =>
      max((widget.unit == WeightUnit.kg ? 200 : 450) ~/ _step, _pinned + 4);

  double get _height => (widget.room - _below).clamp(_shortest, _tallest);

  @override
  void didUpdateWidget(StackPicker old) {
    super.didUpdateWidget(old);
    final still =
        ZMotion.calm(context) ||
        old.unit != widget.unit ||
        old.equipment != widget.equipment;
    if (_pinned == _stackMotion.goal && !still) return;
    _stackMotion.go(_pinned, still: still);
    still ? _motion.redraw() : _motion.start();
  }

  @override
  void dispose() {
    _motion.dispose();
    _numbers.dispose();
    super.dispose();
  }

  void _send(double shown) {
    final next = shown.clamp(0.0, heaviestShown);
    if (next == _shown) return;
    unawaited(HapticFeedback.lightImpact());
    widget.onChanged(next / weightIn(1, widget.unit));
  }

  void _pin(int place) => _send(_at(place));

  /// The plates follow the finger: upwards leads to the heavier ones.
  void _go(int places) {
    if (places == 0) return;
    _pin((places < 0 ? _under : _pinned) + places);
  }

  void _hold(bool held) {
    if (_stackMotion.held == held || ZMotion.calm(context)) return;
    _stackMotion.held = held;
    _motion.start();
  }

  void _start(StackScene scene, Size size) {
    _drag
      ..pitch = StackScene.pitch * scene.scaleIn(size)
      ..start();
    _hold(true);
  }

  void _end(DragEndDetails details) {
    _hold(false);
    _go(-_drag.flick(details.primaryVelocity ?? 0));
  }

  @override
  Widget build(BuildContext context) {
    final z = context.z;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _stack(context),
        const SizedBox(height: 14),
        Row(
          spacing: 8,
          children: [
            for (final extra in _extras) Expanded(child: _extraButton(extra)),
          ],
        ),
        const SizedBox(height: 14),
        Text(
          'Swipe, or tap a plate',
          textAlign: TextAlign.center,
          style: ZText.small.copyWith(color: z.inkSoft),
        ),
      ],
    );
  }

  Widget _extraButton(double extra) {
    final z = context.z;
    final on = _added == extra;
    final label = extra == 0 ? 'Exact' : '+ ${numberText(extra)}';
    return ZTap(
      label: label,
      selected: on,
      corner: 22,
      onTap: () {
        final base = _base;
        setState(() => _extra = extra);
        _send(base + extra);
      },
      child: Container(
        height: ZSize.touch,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        alignment: Alignment.center,
        decoration: ShapeDecoration(
          color: on ? z.selected : z.page,
          shape: const StadiumBorder(),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            label,
            style: ZText.smallStrong.copyWith(color: on ? z.onSelected : z.ink),
          ),
        ),
      ),
    );
  }

  Widget _stack(BuildContext context) {
    final pinned = _pinned;
    String weight(double shown) => '${numberText(shown)} ${widget.unit.name}';
    final more = _at(pinned + 1);
    final less = _at(_under - 1);
    final scene = StackScene(
      motion: _stackMotion,
      count: _count,
      label: (place) => numberText((place + 1) * _step),
      numbers: _numbers,
      height: _height,
      repaint: _motion,
    );
    return Semantics(
      container: true,
      label: 'Weight stack',
      value: weight(_shown),
      increasedValue: weight(min(more, heaviestShown)),
      decreasedValue: weight(less),
      onIncrease: () => _pin(pinned + 1),
      onDecrease: () => _pin(_under - 1),
      excludeSemantics: true,
      child: SizedBox(
        height: _height,
        child: LayoutBuilder(
          builder: (context, room) => GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapUp: (tap) => _pin(
              scene.placeAt(scene.inside(tap.localPosition, room.biggest)),
            ),
            onVerticalDragStart: (_) => _start(scene, room.biggest),
            onVerticalDragUpdate: (way) => _go(-_drag.move(way.delta.dy)),
            onVerticalDragEnd: _end,
            onVerticalDragCancel: () => _hold(false),
            child: FadingEdges(
              below: true,
              child: RepaintBoundary(
                child: CustomPaint(size: Size.infinite, painter: scene),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
