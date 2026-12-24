import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/weight_step.dart';

/// The numbers a number field or ruler moves through.
typedef StepScale = ({double value, StepGrid grid, double min, double max});

const _near = 1e-6;

bool _same(double a, double b) => (a - b).abs() < _near;

/// The motion of the number fields and the ruler, as in `workout.html`: the
/// position follows the finger, a flick slows down and snaps, the ends stop and
/// every value that passes gives a light tick.
///
/// [position] counts the values of the grid. A value between two of them lies
/// between them, and the first movement leads to the grid. With [ownStop] such
/// a value gets a place of its own while it is the value, so that a wheel can
/// show it in its middle.
// policy: allow-public-api shared by the number fields and the ruler
class StepMotion {
  StepMotion({
    required TickerProvider vsync,
    required StepScale scale,
    required this.extent,
    required this.flickLimit,
    required this.onChanged,
    this.onRolling,
    this.ownStop = false,
  }) : _scale = scale,
       _value = scale.value,
       position = AnimationController.unbounded(vsync: vsync) {
    _placeStop(_value);
    position
      ..value = positionOf(_value)
      ..addListener(_tickPassing);
  }

  /// Pixels per step.
  final double extent;

  /// The most steps a flick adds.
  final int flickLimit;
  final bool ownStop;
  final ValueChanged<double> onChanged;

  /// The value passing the mark while the position rolls after a flick or a
  /// tap, and null once it stands. [onChanged] names the value it stops at
  /// right away, so that whatever saves takes that one.
  final ValueChanged<double?>? onRolling;
  final AnimationController position;

  /// The value between two of the grid that has a place of its own, else null.
  /// A painter repaints when it changes.
  final stop = ValueNotifier<double?>(null);

  /// The place of [stop].
  var _stopAt = 0.0;

  /// True when the phone asks for less motion.
  bool calm = false;

  StepScale _scale;

  /// The last value taken from or given to the parent.
  double _value;
  double? _start;
  var _travel = 0.0;
  var _flinging = false;
  var _rolling = false;
  var _ticking = false;
  var _ticked = 0.0;

  /// True when the last touch only stopped a flick, so it is not a tap.
  bool caught = false;

  StepScale get scale => _scale;

  void _placeStop(double value) {
    final at = _scale.grid.positionOf(value);
    final between = (at - at.roundToDouble()).abs() > _near;
    _stopAt = at.floorToDouble() + 1;
    stop.value = ownStop && between ? value : null;
  }

  /// Where [value] lies.
  double positionOf(double value) {
    final own = stop.value;
    if (own != null && _same(value, own)) return _stopAt;
    var at = _scale.grid.positionOf(value);
    if ((at - at.roundToDouble()).abs() < _near) at = at.roundToDouble();
    // The own place pushes all above it up by one.
    return own != null && at >= _stopAt ? at + 1 : at;
  }

  /// The first position of the range.
  double get first =>
      (_scale.grid.positionOf(_scale.min) - _near).ceilToDouble();

  /// The last position of the range.
  double get last =>
      (_scale.grid.positionOf(_scale.max) + _near).floorToDouble() +
      (stop.value == null ? 0 : 1);

  double _inRange(double at) => at.clamp(first, last);

  /// The whole position nearest to [at].
  double snap(double at) => _inRange(at.roundToDouble());

  /// The value at a whole position.
  double valueAt(double at) {
    final own = stop.value;
    if (own != null && (at - _stopAt).abs() < 0.5) return own;
    final below = own != null && at > _stopAt ? at - 1 : at;
    return _scale.grid.valueAt(below).clamp(_scale.min, _scale.max);
  }

  /// The position [steps] values away from the value.
  double _target(int steps) {
    final from = positionOf(_value);
    final whole = steps > 0
        ? (from + _near).floorToDouble()
        : (from - _near).ceilToDouble();
    return _inRange(whole + steps);
  }

  /// The value [steps] away, or null at an end.
  double? neighbour(int steps) {
    if (steps == 0) return null;
    final next = valueAt(_target(steps));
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
    _placeStop(_value);
    position.value = positionOf(_value);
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
    _report(valueAt(_draggedTo(start)));
  }

  /// The position a drag from [start] stops at. From between two values, the
  /// first stop lies the way of the finger.
  double _draggedTo(double start) {
    final nearest = snap(position.value);
    if (_travel > 0) {
      return max(nearest, _inRange((start - _near).ceilToDouble()));
    }
    if (_travel < 0) {
      return min(nearest, _inRange((start + _near).floorToDouble()));
    }
    return nearest;
  }

  /// The finger lifts with [velocity] in pixels per second, positive upwards in
  /// value.
  void release(double velocity) {
    final start = _start;
    if (start == null) return;
    _start = null;
    final from = _draggedTo(start);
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
    final to = _target(steps);
    _follow();
    _roll();
    _report(valueAt(to));
    _glide(to, 200);
  }

  /// The parent rebuilt. A value changed from outside rolls into place.
  void update(StepScale next) {
    final old = _scale;
    final outside = !_same(next.value, old.value) && !_same(next.value, _value);
    if (!outside && next.grid == old.grid) {
      _scale = next;
      return;
    }
    final target = outside ? next.value : _value;
    final before = _value;
    final away = position.value - positionOf(before);
    _scale = next;
    _value = target;
    _placeStop(target);
    final start = _start;
    if (start != null) {
      final shift = positionOf(target) - (position.value - away);
      _start = start + shift;
      position.value += shift;
      return;
    }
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
    // It rolls from where it was, three values at most.
    final behind = away + positionOf(before) - positionOf(target);
    position.value = positionOf(target) + behind.clamp(-3, 3);
    _glide(positionOf(target), 200);
  }

  void dispose() {
    position.dispose();
    stop.dispose();
  }
}
