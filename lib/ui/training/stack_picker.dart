import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../domain/exercise.dart';
import '../../domain/profile.dart';
import '../../domain/weight_step.dart';
import '../../domain/wording.dart';
import '../../theme/palettes.dart';
import '../../theme/zenith_tokens.dart';
import '../haptics.dart';
import 'choice_pill.dart';
import 'drawing_room.dart';
import 'fading_edges.dart';
import 'solid_motion.dart';
import 'solid_plates.dart';
import 'stack_scene.dart';

const _tallest = 340.0;

/// Still shows the pinned plate and its neighbours, which are not made smaller.
const _shortest = 96.0;

/// The weight stack of a machine or cable, close to its pin: swipe the plates
/// past it or tap one. Small weights come on top.
class StackPicker extends StatefulWidget {
  const StackPicker({
    required this.equipment,
    required this.kg,
    required this.unit,
    required this.onChanged,
    this.room = double.infinity,
    this.above,
    super.key,
  });
  final Equipment equipment;
  final double kg;
  final WeightUnit unit;
  final ValueChanged<double> onChanged;

  /// The height there is for the picker. Below the shortest stack it scrolls.
  final double room;

  /// What stands above the stack and takes its share of [room].
  final Widget? above;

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
  )..addListener(_clickAtPin);

  int? _scrollGoal;
  int? _lastPlate;

  // Sample once per redraw, even if a slow frame ran several motion steps.
  void _clickAtPin() {
    if (_scrollGoal == null) return;
    final plate = _stackMotion.at.round();
    if (plate != _lastPlate) {
      _lastPlate = plate;
      unawaited(Haptics.selectionClick());
    }
    if (plate == _scrollGoal) _scrollGoal = null;
  }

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

  @override
  void didUpdateWidget(StackPicker old) {
    super.didUpdateWidget(old);
    final changed =
        old.unit != widget.unit || old.equipment != widget.equipment;
    if (changed || _pinned != _scrollGoal) _scrollGoal = null;
    final still = ZMotion.calm(context) || changed;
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

  void _send(double shown, {int? scrollGoal}) {
    final next = shown.clamp(0.0, heaviestShown);
    if (next == _shown) return;
    _scrollGoal = scrollGoal;
    if (scrollGoal == null) {
      unawaited(Haptics.lightImpact());
    } else {
      _lastPlate = _stackMotion.at.round();
    }
    widget.onChanged(next / weightIn(1, widget.unit));
  }

  void _pin(int place) => _send(_at(place));

  /// The plates follow the finger: upwards leads to the heavier ones.
  void _go(int places) {
    if (places == 0) return;
    final goal = ((places < 0 ? _under : _pinned) + places).clamp(
      -1,
      _count - 1,
    );
    _send(_at(goal), scrollGoal: goal);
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
    // Keep direct dragging one to one and limit the glide after release.
    final speed = (details.primaryVelocity ?? 0) * .4;
    _go(-_drag.flick(speed).clamp(-3, 3));
  }

  @override
  Widget build(BuildContext context) => DrawingRoom(
    room: widget.room,
    least: _shortest,
    most: _tallest,
    above: widget.above,
    drawing: LayoutBuilder(
      builder: (context, box) => _stack(context, box.maxHeight),
    ),
    below: _controls(context),
  );

  Widget _controls(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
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
        style: ZText.small.copyWith(color: context.z.inkSoft),
      ),
    ],
  );

  Widget _extraButton(double extra) => ChoicePill(
    extra == 0 ? 'Exact' : '+ ${numberText(extra)}',
    chosen: _added == extra,
    onTap: () {
      final base = _base;
      setState(() => _extra = extra);
      _send(base + extra);
    },
  );

  Widget _stack(BuildContext context, double height) {
    final pinned = _pinned;
    String weight(double shown) => '${numberText(shown)} ${widget.unit.name}';
    final more = _at(pinned + 1);
    final less = _at(_under - 1);
    final scene = StackScene(
      motion: _stackMotion,
      count: _count,
      label: (place) => numberText((place + 1) * _step),
      numbers: _numbers,
      tones: context.art.pickers,
      height: height,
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
    );
  }
}
