import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import 'progress_axis.dart';

/// One exercise over the shown times, with a gap where it was not done. A time
/// that was weaker than the one before has a hollow dot, the chosen one an
/// orange dot on an upright line.
class ProgressLinePainter extends CustomPainter {
  const ProgressLinePainter({
    required this.values,
    required this.weaker,
    required this.axis,
    required this.chosen,
    required this.line,
    required this.ground,
    required this.accent,
    required this.marker,
  });

  /// One for each time, null where the exercise was not done.
  final List<double?> values;
  final List<bool> weaker;
  final ProgressAxis axis;
  final int chosen;
  final Color line;

  /// The colour of the card, which fills a hollow dot.
  final Color ground;
  final Color accent;

  /// The upright line at the chosen time.
  final Color marker;

  static const height = 58.0;
  static const _bottom = 50.0;
  static const _rise = 42.0;
  static const _overhang = 4.0;

  @override
  void paint(Canvas canvas, Size size) {
    final done = values.whereType<double>();
    if (done.isEmpty) return;
    // Of all times, so that paging keeps the scale.
    final low = done.reduce(math.min);
    final high = done.reduce(math.max);
    Offset at(int index) => Offset(
      axis.xOf(index, size.width),
      high == low
          ? _bottom - _rise / 2
          : _bottom - (values[index]! - low) / (high - low) * _rise,
    );
    final chosenX = axis.xOf(chosen, size.width);
    canvas.drawLine(
      Offset(chosenX, -_overhang),
      Offset(chosenX, size.height + _overhang),
      Paint()
        ..color = marker
        ..strokeWidth = 2,
    );
    _lines(canvas, at);
    for (var index = axis.first; index < axis.end; index++) {
      if (values[index] != null) _dot(canvas, at(index), index);
    }
  }

  void _lines(Canvas canvas, Offset Function(int index) at) {
    final path = Path();
    var open = false;
    for (var index = axis.first; index < axis.end; index++) {
      if (values[index] == null) {
        open = false;
        continue;
      }
      final point = at(index);
      if (open && !axis.folds.contains(index - 1)) {
        path.lineTo(point.dx, point.dy);
      } else {
        path.moveTo(point.dx, point.dy);
      }
      open = true;
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = line
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round,
    );
  }

  void _dot(Canvas canvas, Offset point, int index) {
    final isChosen = index == chosen;
    final hollow = !isChosen && weaker[index];
    final radius = isChosen
        ? 5.5
        : hollow
        ? 3.5
        : 2.4;
    canvas.drawCircle(
      point,
      radius,
      Paint()
        ..color = isChosen
            ? accent
            : hollow
            ? ground
            : line,
    );
    if (!isChosen && !hollow) return;
    canvas.drawCircle(
      point,
      radius,
      Paint()
        ..color = isChosen ? ground : line
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
  }

  @override
  bool shouldRepaint(ProgressLinePainter old) =>
      chosen != old.chosen ||
      axis.first != old.axis.first ||
      axis.count != old.axis.count ||
      !setEquals(axis.folds, old.axis.folds) ||
      line != old.line ||
      ground != old.ground ||
      accent != old.accent ||
      marker != old.marker ||
      !listEquals(values, old.values) ||
      !listEquals(weaker, old.weaker);
}
