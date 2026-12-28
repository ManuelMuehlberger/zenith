import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../ui/charts/fold.dart';
import 'progress_axis.dart';

/// One exercise over the shown times, with a gap where it was not done. A time
/// that was weaker than the one before has a hollow dot, the chosen one an
/// orange dot on an upright line.
class ProgressLinePainter extends CustomPainter {
  const ProgressLinePainter({
    required this.values,
    this.gaps = const [],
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
  final List<(int, int)> gaps;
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

  /// From the middle of a point to a fold that fills the gap beside it.
  static const _beside = 7.0;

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
    _folds(canvas, size, at);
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

  /// A fold hangs from the line, from the time before it to the one after it.
  void _folds(Canvas canvas, Size size, Offset Function(int index) at) {
    double edge(int index) => math.min(at(index).dy, size.height - foldLeast);
    void fold(double x, double width, int after) {
      if (width <= 0) return;
      final before = values.lastIndexWhere((v) => v != null, after);
      final next = values.indexWhere((v) => v != null, after + 1);
      final from = before < 0 ? next : before;
      paintFold(
        canvas,
        Rect.fromCenter(
          center: Offset(x, size.height / 2),
          width: width,
          height: size.height,
        ),
        // Fainter than the line, which matters more.
        stripe: line.withValues(alpha: .3),
        shade: line.withValues(alpha: .08),
        from: edge(from),
        to: edge(next < 0 ? from : next),
      );
    }

    for (final after in axis.folds) {
      // A wide fold of this exercise covers it.
      if (gaps.any((g) => g.$1 <= after && after < g.$2 && g.$2 - g.$1 > 1)) {
        continue;
      }
      fold(axis.foldCenter(after, size.width), axis.pleat(size.width), after);
    }
    for (final (left, right) in gaps) {
      final a = axis.xOf(left, size.width);
      final b = axis.xOf(right, size.width);
      if (right == left + 1) {
        fold((a + b) / 2, math.min(foldWidth, (b - a) * .65), left);
        continue;
      }
      // The whole gap between the two points, or to the edge of the chart
      // where one of them is on another page.
      final keep = math.min(_beside, (b - a) * .175);
      final from = axis.shows(left) ? a + keep : 0.0;
      final to = axis.shows(right) ? b - keep : size.width;
      fold((from + to) / 2, to - from, left);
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
      if (open &&
          !axis.folds.contains(index - 1) &&
          !gaps.contains((index - 1, index))) {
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
      !listEquals(gaps, old.gaps) ||
      axis.total != old.axis.total ||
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
