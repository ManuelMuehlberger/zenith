import 'dart:math';

/// Finger movement for one exercise, as in `workout.html`.
const notchExtent = 170.0;

/// Movements below this do nothing. Longer than the 14 px of the prototype, as
/// a finger that only meant to tap moved the exercises.
const notchSlop = 22.0;

/// How far before a notch the list clicks over to it.
const _pull = 0.4;

/// A flick is faster than this, in pixels per millisecond, and at least this
/// long. Both above the prototype, so that a twitch of the thumb is none.
const _flickSpeed = 0.9;
const _flickWay = 70.0;

/// One finger on the window. A position counts exercises: 0 is the start with
/// the cover, 1 the first exercise.
class NotchDrag {
  NotchDrag({
    required this.from,
    required this.first,
    required this.last,
    required double y,
    required Duration time,
  }) : _startY = y,
       _startTime = time,
       _y = y,
       _time = time,
       _notch = from,
       target = from.toDouble();

  /// Where the window stood, or was on its way to, when the finger came.
  final int from;

  /// The ends of the list.
  final int first;
  final int last;
  final double _startY;
  final Duration _startTime;
  double _y;
  Duration _time;

  /// Pixels per millisecond, positive when the finger moves up.
  var _speed = 0.0;
  int _notch;

  /// The position the window follows.
  double target;

  /// False until the finger moved further than the slop.
  var slid = false;

  /// The finger is at [y]. True when the window clicks over to another
  /// exercise.
  bool move(double y, Duration time) {
    final way = _startY - y;
    if (!slid && way.abs() < notchSlop) return false;
    slid = true;
    final passed = (time - _time).inMicroseconds / 1000;
    if (passed > 0) {
      _speed = 0.6 * (_y - y) / passed + 0.4 * _speed;
      _y = y;
      _time = time;
    }
    // One exercise at first, and one more for every 400 ms of a slow drag.
    final reach = 1.3 + (time - _startTime).inMilliseconds ~/ 400;
    final dragged = (way / notchExtent).clamp(
      max(first - from - 0.3, -reach),
      min(last - from + 0.3, reach),
    );
    final notches = (dragged.sign * (dragged.abs() + _pull).floor())
        .toInt()
        .clamp(first - from, last - from);
    final rest = (dragged - notches).clamp(-0.6, 0.6).toDouble();
    target = from + notches + detent(rest);
    final clicked = from + notches != _notch;
    _notch = from + notches;
    return clicked;
  }

  /// The finger left at [y]: the position to go to, and whether a flick clicked
  /// over to it.
  ({int to, bool clicked}) end(double y) {
    var to = _notch;
    final flick =
        to == from &&
        _speed.abs() > _flickSpeed &&
        (_startY - y).abs() > _flickWay;
    if (flick) to = (to + _speed.sign.toInt()).clamp(first, last);
    return (to: to, clicked: flick && to != from);
  }
}

/// The list follows slowly at first and pulls back until it clicks over.
double detent(double rest) =>
    rest.sign * 0.46 * pow(rest.abs() / 0.6, 2.8).toDouble();
