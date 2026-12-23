import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// The numbers a wheel or ruler moves through.
typedef StepScale = ({double value, double step, double min, double max});

const _near = 1e-6;

bool _same(double a, double b) => (a - b).abs() < _near;

/// The motion of the number wheel and the ruler, as in `workout.html`: the
/// position follows the finger, a flick slows down and snaps, the ends stop and
/// every value that passes gives a light tick.
///
/// [position] counts in steps, so at rest it is value / step. The values a
/// gesture can reach are whole steps apart. With [fixedGrid] they are the
/// multiples of the step, else they are counted from the value the gesture
/// started at, so that 21 with a step of 2.5 goes to 23.5.
// policy: allow-public-api shared by the wheel and the ruler
class StepMotion {
  StepMotion({
    required TickerProvider vsync,
    required StepScale scale,
    required this.extent,
    required this.flickLimit,
    required this.onChanged,
    this.onRolling,
    this.fixedGrid = false,
  }) : _scale = scale,
       _value = scale.value,
       position = AnimationController.unbounded(
         vsync: vsync,
         value: scale.value / scale.step,
       ) {
    _phase = _phaseOf(_value);
    position.addListener(_tickPassing);
  }

  /// Pixels per step.
  final double extent;

  /// The most steps a flick adds.
  final int flickLimit;
  final bool fixedGrid;
  final ValueChanged<double> onChanged;

  /// The value passing the mark while the position rolls after a flick or a
  /// tap, and null once it stands. [onChanged] names the value it stops at
  /// right away, so that whatever saves takes that one.
  final ValueChanged<double?>? onRolling;
  final AnimationController position;

  /// True when the phone asks for less motion.
  bool calm = false;

  StepScale _scale;

  /// The last value taken from or given to the parent.
  double _value;
  late double _phase;
  double? _start;
  var _travel = 0.0;
  var _flinging = false;
  var _rolling = false;
  var _ticking = false;
  var _ticked = 0.0;

  /// True when the last touch only stopped a flick, so it is not a tap.
  bool caught = false;

  StepScale get scale => _scale;

  double _phaseOf(double value) {
    if (fixedGrid) return 0;
    final steps = value / _scale.step;
    return steps - (steps + _near).floorToDouble();
  }

  /// The first position of the range.
  double get first =>
      (_scale.min / _scale.step - _phase + (fixedGrid ? -_near : _near))
          .roundedDown(up: fixedGrid) +
      _phase;

  /// The last position of the range.
  double get last =>
      (_scale.max / _scale.step - _phase + (fixedGrid ? _near : -_near))
          .roundedDown(up: !fixedGrid) +
      _phase;

  double _inRange(double at) => at.clamp(first, last);

  /// The position of the value nearest to [at].
  double snap(double at) => _inRange((at - _phase).roundToDouble() + _phase);

  /// The value at a position.
  double valueAt(double at) {
    final value = (at * _scale.step).clamp(_scale.min, _scale.max);
    return (value * 1000).round() / 1000;
  }

  /// The value [steps] away, or null at an end.
  double? neighbour(int steps) {
    final next = valueAt(snap(_value / _scale.step + steps));
    return _same(next, _value) ? null : next;
  }

  /// Starts to say what passes, from the value at the mark now.
  void _roll() {
    if (calm) return;
    _rolling = true;
    onRolling?.call(valueAt(snap(position.value)));
  }

  void _stopRolling() {
    if (!_rolling) return;
    _rolling = false;
    onRolling?.call(null);
  }

  void _tickPassing() {
    if (_rolling) onRolling?.call(valueAt(snap(position.value)));
    if (!_ticking) return;
    final passing = valueAt(snap(position.value));
    if (_same(passing, _ticked)) return;
    _ticked = passing;
    HapticFeedback.lightImpact();
  }

  void _report(double next) {
    if (_same(next, _value)) return;
    _value = next;
    onChanged(next);
  }

  /// Puts the position and the grid on the value.
  void _settle() {
    _flinging = false;
    _ticking = false;
    _phase = _phaseOf(_value);
    position.value = _value / _scale.step;
    _stopRolling();
  }

  void _glide(double to, int milliseconds) {
    if (calm) {
      position.value = to;
      _settle();
      return;
    }
    position
        .animateTo(
          to,
          duration: Duration(milliseconds: milliseconds),
          curve: Curves.easeOutCubic,
        )
        .then((_) => _settle());
  }

  void _follow() {
    _ticking = true;
    _ticked = valueAt(snap(position.value));
  }

  /// A finger touches: a flick that still runs stops where it is.
  void touch() {
    caught = _flinging;
    if (_flinging) {
      _flinging = false;
      position.stop();
      final stop = snap(position.value);
      _stopRolling();
      _report(valueAt(stop));
      _glide(stop, 200);
    } else if (!position.isAnimating) {
      _settle();
    }
  }

  void dragStart() {
    position.stop();
    _flinging = false;
    _stopRolling();
    _start = position.value;
    _travel = 0;
    _follow();
  }

  /// Moves by [steps], following the finger.
  void drag(double steps) {
    final start = _start;
    if (start == null) return;
    _travel += steps;
    position.value = _inRange(start + _travel);
    _report(valueAt(snap(position.value)));
  }

  /// The finger lifts with [velocity] in pixels per second, positive upwards in
  /// value.
  void release(double velocity) {
    if (_start == null) return;
    _start = null;
    final from = snap(position.value);
    final flick = velocity.abs() > 350
        ? (velocity * 0.17 / extent).round().clamp(-flickLimit, flickLimit)
        : 0;
    final to = _inRange(from + flick);
    _flinging = !_same(to, from);
    if (_flinging) _roll();
    _report(valueAt(to));
    _glide(to, (180 + (to - from).abs() * 45).clamp(180, 810).round());
  }

  /// A tap or a screen reader moves [steps] from the value.
  void move(int steps) {
    if (neighbour(steps) == null) return;
    _flinging = false;
    final to = snap(_value / _scale.step + steps);
    _follow();
    _roll();
    _report(valueAt(to));
    _glide(to, 200);
  }

  /// The parent rebuilt. A value changed from outside rolls into place.
  void update(StepScale next) {
    final old = _scale;
    _scale = next;
    final outside = !_same(next.value, old.value) && !_same(next.value, _value);
    if (!outside && next.step == old.step) return;
    final target = outside ? next.value : _value;
    final shift = target / next.step - _value / old.step;
    final start = _start;
    if (start != null) {
      _value = target;
      _phase = _phaseOf(target);
      _start = start + shift;
      position.value += shift;
      return;
    }
    final away =
        position.value - _value / old.step + (_value - target) / next.step;
    position.stop();
    _ticking = false;
    _flinging = false;
    // The parent is building, so it hears that nothing rolls a frame later.
    if (_rolling) {
      _rolling = false;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        onRolling?.call(null);
      });
    }
    _value = target;
    _phase = _phaseOf(target);
    position.value = target / next.step + away.clamp(-3, 3);
    _glide(target / next.step, 200);
  }

  void dispose() => position.dispose();
}

extension on double {
  double roundedDown({required bool up}) =>
      up ? ceilToDouble() : floorToDouble();
}
