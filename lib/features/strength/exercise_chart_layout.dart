import 'dart:math';

import 'package:flutter/painting.dart';

import '../../domain/calendar.dart';
import '../../domain/wording.dart';

/// One workout of the chart.
class LiftPoint {
  const LiftPoint({
    required this.date,
    required this.step,
    required this.inFrame,
    this.line,
  });
  final DateTime date;

  /// The height of the stairs.
  final double step;

  /// The height of the line above them, where there is one.
  final double? line;
  final bool inFrame;
}

/// A number on a step, or a month under the chart.
typedef LiftLabel = ({String text, Rect rect, bool bold});

/// Where the stairs, the line and the numbers of an exercise are. [points] are
/// oldest first and not empty.
class LiftLayout {
  LiftLayout({
    required this.points,
    required this.today,
    required this.size,
    required this.shown,
    required this.picked,
    required this.text,
    required this.measure,
  }) {
    _range();
    _stairs();
    _placeLabels();
    _placeMonths();
  }

  final List<LiftPoint> points;
  final DateTime today;

  /// Of the stairs and the line, without the months below.
  final Size size;

  /// The workout the dot stands on.
  final int shown;

  /// Whether it was picked, which shows a line through it.
  final bool picked;

  /// The number of a step, with its unit when [long].
  final String Function(double step, {required bool long}) text;
  final Size Function(String text, {required bool bold}) measure;

  static const dotRadius = 6.5;

  late final double _low;
  late final double _high;
  late final int _span = daysBetween(points.first.date, today);

  /// One for each row of workouts with the same number, left to right.
  final steps = <Rect>[];

  /// The step of each workout.
  final stepOfPoint = <int>[];
  final labels = <LiftLabel>[];
  final months = <LiftLabel>[];

  double _timeX(DateTime date) =>
      size.width * daysBetween(points.first.date, date) / _span;

  /// Where a workout is across the chart. Workouts of one day alone are spread
  /// over the whole width.
  double x(int index) => _span > 0
      ? _timeX(points[index].date)
      : size.width * (index + 0.5) / points.length;

  double _y(double value) => _high == _low
      ? size.height / 2
      : size.height - (value - _low) / (_high - _low) * (size.height - 10);

  /// Where the dot of a workout goes: on the line, or without one on its part
  /// of the stairs. Kept inside so that it is not cut.
  Offset at(int index) =>
      Offset(_atX(index), _y(points[index].line ?? points[index].step));

  double _atX(int index) {
    if (points.length == 1) return size.width / 2;
    if (hasLine) return 1 + x(index) * (size.width - 8) / size.width;
    final next = index + 1 < points.length ? x(index + 1) : size.width;
    return ((x(index) + next) / 2).clamp(dotRadius, size.width - dotRadius);
  }

  bool get hasLine => points.length > 1 && points.first.line != null;

  /// The line is dark up to here and white from here on.
  int get split {
    final first = points.indexWhere((point) => point.inFrame);
    return first < 0 ? points.length - 1 : max(0, first - 1);
  }

  Rect get chosenStep => steps[stepOfPoint[shown]];

  double? get cursor => picked ? at(shown).dx : null;

  int nearest(double dx) {
    var best = 0;
    for (var i = 1; i < points.length; i++) {
      if ((at(i).dx - dx).abs() < (at(best).dx - dx).abs()) best = i;
    }
    return best;
  }

  /// The lowest step still has room for its number.
  void _range() {
    final values = points.map((point) => point.step);
    final least = values.reduce(min);
    _high = points.map((p) => max(p.step, p.line ?? p.step)).reduce(max);
    final room = measure('0', bold: true).height + 10;
    final plot = size.height - 10;
    final fits = plot > room
        ? (least * plot - _high * room) / (plot - room)
        : 0.0;
    _low = min(least * 0.55, fits);
  }

  void _stairs() {
    final starts = <int>[];
    for (var i = 0; i < points.length; i++) {
      final same =
          i > 0 &&
          text(points[i].step, long: false) ==
              text(points[i - 1].step, long: false);
      if (!same) starts.add(i);
      stepOfPoint.add(starts.length - 1);
    }
    for (final (index, start) in starts.indexed) {
      steps.add(
        Rect.fromLTRB(
          index == 0 ? 0 : x(start),
          _y(points[start].step),
          index + 1 < starts.length ? x(starts[index + 1]) : size.width,
          size.height,
        ),
      );
    }
  }

  /// The chosen step first, so that it always gets its number if there is room.
  void _placeLabels() {
    final chosen = stepOfPoint[shown];
    for (final index in [
      chosen,
      for (var i = 0; i < steps.length; i++)
        if (i != chosen) i,
    ]) {
      final value = points[stepOfPoint.indexOf(index)].step;
      final label = index == chosen
          ? _fit(index, text(value, long: true), bold: true, within: true) ??
                _fit(index, text(value, long: false), bold: true)
          : _fit(index, text(value, long: false), bold: false, within: true);
      if (label != null) labels.add(label);
    }
  }

  /// A number on step [index] that touches neither another one, the line nor an
  /// edge. [within] keeps it on its own step.
  LiftLabel? _fit(
    int index,
    String number, {
    required bool bold,
    bool within = false,
  }) {
    final step = steps[index];
    final box = measure(number, bold: bold);
    if (within && step.width < box.width + 5) return null;
    final inset = min(6.0, max(0.0, (step.width - box.width) / 2));
    final line = cursor;
    for (final wanted in [
      step.left + inset,
      if (line != null) ...[line + 5, line - 5 - box.width],
    ]) {
      final double right = max(1, size.width - box.width - 1);
      final left = wanted.clamp(1.0, right);
      if (within && (left < step.left || left + box.width > step.right)) {
        continue;
      }
      // Just under the edge of the step, else lower to get past the dot.
      for (final below in const [5.0, 12.0]) {
        final rect = Offset(left, _top(left, left + box.width) + below) & box;
        if (_free(rect)) return (text: number, rect: rect, bold: bold);
      }
    }
    return null;
  }

  /// The lowest top of the stairs between two places, so that a number there is
  /// wholly on them.
  double _top(double from, double to) => steps
      .where((step) => step.right > from - 2 && step.left < to + 2)
      .fold<double>(0, (top, step) => max(top, step.top));

  bool _free(Rect rect) {
    final line = cursor;
    if (rect.bottom > size.height - 1) return false;
    if (line != null && line > rect.left - 2 && line < rect.right + 2) {
      return false;
    }
    if (labels.any((other) => other.rect.inflate(3).overlaps(rect))) {
      return false;
    }
    if (rect.inflate(dotRadius + 2).contains(at(shown))) return false;
    return !_crossed(rect.inflate(3));
  }

  bool _crossed(Rect rect) {
    if (!hasLine) return false;
    for (var i = 1; i < points.length; i++) {
      final (from, to) = (at(i - 1), at(i));
      if (to.dx < rect.left || from.dx > rect.right) continue;
      final parts = max(1, ((to - from).distance / 2).ceil());
      for (var part = 0; part <= parts; part++) {
        if (rect.contains(Offset.lerp(from, to, part / parts)!)) return true;
      }
    }
    return false;
  }

  /// Every month if they fit, over a year every third or sixth, over two years
  /// only the years, over many years every second or fifth of them.
  void _placeMonths() {
    final days = daysBetween(points.first.date, today);
    for (final every in [
      if (days <= 366) ...[1, 2],
      if (days <= 731) ...[3, 6],
      ...[12, 24, 60, 120],
    ]) {
      months
        ..clear()
        ..addAll(_monthsEvery(every));
      // A few days can be without the start of a month.
      if (months.isEmpty) return months.add(_monthOfFirst());
      var free = double.negativeInfinity;
      final fits = months.every((month) {
        final clear = month.rect.left >= free;
        free = month.rect.right + 8;
        return clear;
      });
      if (fits) return;
    }
  }

  /// The short month, as the wording writes it in a date.
  String _monthName(DateTime month) =>
      dayText(month, DateTime(month.year, 12, 31)).split(' ').last;

  LiftLabel _monthOfFirst() {
    final name = _monthName(points.first.date);
    final box = measure(name, bold: false);
    final left = (at(0).dx - box.width / 2).clamp(0.0, size.width - box.width);
    return (text: name, rect: Offset(left, size.height + 6) & box, bold: false);
  }

  Iterable<LiftLabel> _monthsEvery(int every) sync* {
    final first = points.first.date;
    if (_span <= 0) return;
    for (
      var month = DateTime(first.year, first.month + 1);
      !month.isAfter(today);
      month = DateTime(month.year, month.month + 1)
    ) {
      // Counted over the years, so that two years and more stay even.
      if ((month.year * 12 + month.month - 1) % every != 0) continue;
      if (daysBetween(first, month) <= 3) continue;
      final name = every >= 12 ? '${month.year}' : _monthName(month);
      final box = measure(name, bold: false);
      final rect = Offset(_timeX(month), size.height + 6) & box;
      if (rect.right <= size.width) {
        yield (text: name, rect: rect, bold: false);
      }
    }
  }
}
