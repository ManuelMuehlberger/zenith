import 'dart:async';
import 'dart:math';

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import '../../theme/palettes.dart';
import '../../theme/zenith_tokens.dart';
import '../haptics.dart';
import 'level_knob_scene.dart';
import 'picker_title.dart';
import 'solid_motion.dart';
import 'solid_plates.dart';

const _shortest = 160.0;

/// From this far on a finger turns and does not tap.
const _slop = 6.0;

/// Closer to the middle than this a finger has no direction.
const _still = 20.0;

/// The level of a cardio machine as a knob. A finger turns it, a tap on a mark
/// goes there.
class ZLevelKnob extends StatefulWidget {
  const ZLevelKnob({
    required this.level,
    required this.highest,
    required this.onChanged,
    this.room = double.infinity,
    super.key,
  });

  /// 0 for none yet.
  final int level;

  /// The highest level of the gym. A higher [level] stretches the way.
  final int highest;
  final ValueChanged<int> onChanged;

  /// The height there is for the picker.
  final double room;

  @override
  State<ZLevelKnob> createState() => _ZLevelKnobState();
}

class _ZLevelKnobState extends State<ZLevelKnob>
    with SingleTickerProviderStateMixin {
  final _numbers = SolidNumbers();
  late final _motion = SolidMotion(this, _step);

  /// Kept while it is open, so that the marks do not move while it turns.
  late int _top = max(widget.highest, widget.level);
  late int _said = widget.level;
  late double _at = _goal;

  /// Where the finger came down, and the direction it was at last.
  var _from = Offset.zero;
  var _angle = 0.0;

  /// The level between two that the finger is at, while it turns.
  double? _turned;

  double get _goal => max(1, _said).toDouble();

  bool _step() {
    final left = _goal - _at;
    if (left.abs() < .01) {
      _at = _goal;
      return false;
    }
    _at += left * SolidMotion.share;
    return true;
  }

  void _rest() {
    if (ZMotion.calm(context)) {
      _at = _goal;
      _motion.redraw();
    } else {
      _motion.start();
    }
  }

  @override
  void didUpdateWidget(ZLevelKnob old) {
    super.didUpdateWidget(old);
    final top = widget.highest != old.highest
        ? max(widget.highest, widget.level)
        : max(_top, widget.level);
    final moved = top != _top;
    _top = top;
    _said = widget.level;
    if (_turned != null) return;
    if (moved) _at = _goal;
    _rest();
  }

  @override
  void dispose() {
    _motion.dispose();
    _numbers.dispose();
    super.dispose();
  }

  void _pick(int level) {
    final next = level.clamp(1, _top);
    if (next == _said) return;
    _said = next;
    unawaited(Haptics.lightImpact());
    widget.onChanged(next);
  }

  /// Clockwise from the top.
  static double _direction(Offset from, Offset to) =>
      atan2(to.dx - from.dx, from.dy - to.dy);

  void _down(Offset at, LevelKnobScene scene) {
    _from = at;
    _turned = null;
    _angle = _direction(scene.pivot, at);
  }

  void _move(Offset at, LevelKnobScene scene) {
    if (_turned == null && (at - _from).distance < _slop) return;
    final angle = _direction(scene.pivot, at);
    // Across the bottom it goes on the short way.
    final by = (angle - _angle + 3 * pi) % (2 * pi) - pi;
    _angle = angle;
    final from = _turned ?? _at;
    final near = (at - scene.pivot).distance < _still;
    final turned =
        (from + (near ? 0 : by) / (2 * LevelKnobScene.half) * (_top - 1)).clamp(
          1.0,
          _top.toDouble(),
        );
    _turned = turned;
    _at = turned;
    _pick(turned.round());
    _motion.redraw();
  }

  void _up(Offset at, LevelKnobScene scene) {
    if (_turned == null) {
      if (!scene.onKnob(at)) _pick(scene.levelAt(at));
      return;
    }
    _letGo();
  }

  void _letGo() {
    if (_turned == null) return;
    _turned = null;
    _rest();
  }

  Widget _knob(BuildContext context) {
    final scene = LevelKnobScene(
      top: _top,
      at: () => _at,
      lit: () => _said > 0,
      numbers: _numbers,
      tones: context.art.pickers,
      repaint: _motion,
    );
    return LayoutBuilder(
      builder: (context, room) {
        Offset inside(Offset at) => scene.inside(at, room.biggest);
        return RawGestureDetector(
          behavior: HitTestBehavior.opaque,
          gestures: {
            _TurnRecognizer:
                GestureRecognizerFactoryWithHandlers<_TurnRecognizer>(
                  _TurnRecognizer.new,
                  (turn) => turn
                    ..takes = ((at) => scene.onPlate(inside(at)))
                    ..onDown = ((at) => _down(inside(at), scene))
                    ..onMove = ((at) => _move(inside(at), scene))
                    ..onUp = ((at) => _up(inside(at), scene))
                    ..onCancel = _letGo,
                ),
          },
          child: RepaintBoundary(
            child: CustomPaint(size: Size.infinite, painter: scene),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final level = widget.level;
    String said(int of) => of == 0 ? 'none' : 'level $of';
    final titleRoom = max(
      42.0,
      MediaQuery.textScalerOf(context).scale(ZText.label.fontSize!) * 1.25 + 10,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PickerTitle('Level', level == 0 ? '–' : '$level'),
        Semantics(
          container: true,
          slider: true,
          label: 'Level knob',
          value: said(level),
          increasedValue: said(min(_top, level + 1)),
          decreasedValue: said(max(1, level - 1)),
          onIncrease: () => _pick(_said + 1),
          onDecrease: () => _pick(_said - 1),
          excludeSemantics: true,
          child: SizedBox(
            // Below the title, which grows with the text.
            height: (widget.room - titleRoom).clamp(
              _shortest,
              LevelKnobScene.high,
            ),
            child: _knob(context),
          ),
        ),
      ],
    );
  }
}

/// Takes a finger on the plate at once, before what scrolls or pulls the sheet
/// down can.
class _TurnRecognizer extends OneSequenceGestureRecognizer {
  bool Function(Offset at)? takes;
  ValueChanged<Offset>? onDown;
  ValueChanged<Offset>? onMove;
  ValueChanged<Offset>? onUp;
  VoidCallback? onCancel;
  int? _finger;

  @override
  bool isPointerAllowed(PointerDownEvent event) =>
      _finger == null &&
      (takes?.call(event.localPosition) ?? false) &&
      super.isPointerAllowed(event);

  @override
  void addAllowedPointer(PointerDownEvent event) {
    super.addAllowedPointer(event);
    _finger = event.pointer;
    resolve(GestureDisposition.accepted);
    onDown?.call(event.localPosition);
  }

  @override
  void handleEvent(PointerEvent event) {
    if (event is PointerMoveEvent) onMove?.call(event.localPosition);
    if (event is PointerUpEvent) onUp?.call(event.localPosition);
    if (event is PointerCancelEvent) onCancel?.call();
    stopTrackingIfPointerNoLongerDown(event);
  }

  @override
  void didStopTrackingLastPointer(int pointer) => _finger = null;

  @override
  String get debugDescription => 'turn';
}
