import 'dart:math';

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// Moves a solid drawing in steps of a sixtieth of a second until it is still.
/// The drawing repaints with it.
// policy: allow-public-api shared by the pickers
class SolidMotion extends ChangeNotifier {
  SolidMotion(TickerProvider vsync, this._step) {
    _ticker = vsync.createTicker(_tick);
  }

  /// Goes one step and says whether something still moves.
  final bool Function() _step;
  late final Ticker _ticker;
  var _done = 0;

  /// How much of the way that is left is gone in one step.
  static const share = .2;

  void start() {
    if (_ticker.isActive) return;
    _done = 0;
    _ticker.start();
  }

  /// For a change without a movement.
  void redraw() => notifyListeners();

  void _tick(Duration elapsed) {
    final due = elapsed.inMicroseconds * 60 ~/ Duration.microsecondsPerSecond;
    // After a hiccup it goes on slower instead of jumping.
    final steps = min(4, due - _done);
    _done = due;
    for (var i = 0; i < steps; i++) {
      if (_step()) continue;
      _ticker.stop();
      break;
    }
    if (steps > 0) notifyListeners();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }
}

/// Turns the way of a finger into places that are [pitch] apart.
// policy: allow-public-api shared by the pickers
class PlaceDrag {
  PlaceDrag(this.pitch);
  double pitch;
  var _left = 0.0;

  /// The most places a flick goes on.
  static const _far = 12;

  void start() => _left = 0;

  /// The places that were passed since the last one.
  int move(double by) {
    _left += by;
    final places = (_left / pitch).truncate();
    _left -= places * pitch;
    return places;
  }

  /// The places that it goes on at [speed], in pixels per second.
  int flick(double speed) =>
      ((_left + speed * .18) / pitch).round().clamp(-_far, _far);
}
