import 'dart:math';

import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../theme/zenith_tokens.dart';
import 'notch_drag.dart';

/// The share of the way the list covers in a frame of 60 per second while it
/// follows the finger.
const _followShare = 0.38;

/// Where the window is, and how it gets there: it follows a finger, glides to
/// an exercise, grows with its card and folds into a list.
class WindowMotion {
  WindowMotion(
    TickerProvider vsync, {
    required double position,
    required this.onSettled,
  }) : position = AnimationController.unbounded(vsync: vsync, value: position),
       _grow = AnimationController(vsync: vsync, value: 1),
       fold = AnimationController(vsync: vsync, duration: ZMotion.sheet),
       target = ValueNotifier(position.round()) {
    _ticker = vsync.createTicker(_follow);
  }

  /// 0 is the start with the cover, 1 the first exercise.
  final AnimationController position;
  final AnimationController _grow;

  /// 1 while all exercises are a list to move one in.
  final AnimationController fold;

  /// Called when the window stands at [aim] after it moved.
  final VoidCallback onSettled;
  late final Ticker _ticker;

  /// The position the window stands at or is on its way to.
  final ValueNotifier<int> target;
  int get aim => target.value;

  /// True when the phone asks for less motion.
  var calm = false;

  NotchDrag? _drag;
  Duration? _tick;
  var _fromHeight = 0.0;
  var _fromTop = 0.0;

  Listenable get moves => Listenable.merge([position, _grow, fold]);

  double get _left => 1 - ZMotion.overshoot.transform(_grow.value);

  /// What is left of a change of the card's height.
  double get heightShift => _fromHeight * _left;

  /// What is left of a change of the card's top.
  double get topShift => _fromTop * _left;

  /// The card changed by [height] and its top by [top]: it gets there with a
  /// slight overshoot.
  void grow({required double height, required double top}) {
    if (calm) return;
    _fromHeight = heightShift - height;
    _fromTop = topShift - top;
    _grow
      ..value = 0
      ..animateTo(1, duration: ZMotion.folder);
  }

  bool get dragging => _drag?.slid ?? false;

  /// A finger is down at [y]. A glide stops where it is.
  void touch(double y, Duration time, {required int first, required int last}) {
    position.stop();
    _drag = NotchDrag(
      from: aim.clamp(first, last),
      first: first,
      last: last,
      y: y,
      time: time,
    );
  }

  /// True from the moment the finger moved far enough to move the window.
  bool move(double y, Duration time) {
    final drag = _drag;
    if (drag == null) return false;
    if (drag.move(y, time)) HapticFeedback.mediumImpact();
    if (!drag.slid) return false;
    if (calm) {
      position.value = drag.target;
    } else if (!_ticker.isActive) {
      _tick = null;
      _ticker.start();
    }
    return true;
  }

  void _follow(Duration elapsed) {
    final drag = _drag;
    if (drag == null) return;
    final frames =
        (elapsed - (_tick ?? Duration.zero)).inMicroseconds / 1000000 * 60;
    _tick = elapsed;
    final way = drag.target - position.value;
    if (way.abs() > 0.001) {
      position.value += way * (1 - pow(1 - _followShare, frames));
    }
  }

  /// The finger left at [y].
  void release(double y) {
    final drag = _drag;
    if (drag == null) return;
    _drag = null;
    _ticker.stop();
    if (!drag.slid) {
      glideTo(drag.from);
      return;
    }
    final end = drag.end(y);
    if (end.clicked) HapticFeedback.mediumImpact();
    glideTo(end.to);
  }

  /// Rolls to [to], a bit beyond and back.
  void glideTo(int to) {
    target.value = to;
    final from = position.value;
    if (from == to) return onSettled();
    if (calm) {
      position.value = to.toDouble();
      return onSettled();
    }
    position
        .animateTo(
          to.toDouble(),
          duration: (to - from).abs() < 0.5 ? ZMotion.page : ZMotion.folder,
          curve: const _Back(),
        )
        .then((_) => onSettled());
  }

  /// Stands at [to] at once, after the list changed.
  void jumpTo(int to) {
    _drag = null;
    _ticker.stop();
    target.value = to;
    position.value = to.toDouble();
  }

  void dispose() {
    _ticker.dispose();
    position.dispose();
    _grow.dispose();
    fold.dispose();
    target.dispose();
  }
}

/// Ease out with a slight step beyond the end.
class _Back extends Curve {
  const _Back();
  static const _c = 0.8;

  @override
  double transformInternal(double t) {
    final u = t - 1;
    return 1 + (_c + 1) * u * u * u + _c * u * u;
  }
}
