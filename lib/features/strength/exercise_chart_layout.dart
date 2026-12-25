import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

import '../../domain/calendar.dart';
import '../../domain/periods.dart';
import '../../domain/wording.dart';
import 'strength_texts.dart';

/// One workout of the chart.
@immutable
class LiftPoint {
  const LiftPoint({
    required this.date,
    required this.step,
    required this.inFrame,
    this.line,
    this.gapFrom,
  });
  final DateTime date;

  /// The height of the stairs.
  final double step;

  /// The height of the line above them, where there is one.
  final double? line;
  final bool inFrame;

  /// The day from which on there is nothing to show until the next point.
  final DateTime? gapFrom;

  @override
  bool operator ==(Object other) =>
      other is LiftPoint &&
      other.date == date &&
      other.step == step &&
      other.line == line &&
      other.inFrame == inFrame &&
      other.gapFrom == gapFrom;

  @override
  int get hashCode => Object.hash(date, step, line, inFrame, gapFrom);
}

/// A number on a step, or a month under the chart.
typedef LiftLabel = ({String text, Rect rect, bool bold});

/// A long time without the exercise, folded into a narrow strip between two
/// workouts, or after the latest one. Its upper edge falls or rises from the
/// step before it, the top of [rect] or [from], to the next one.
typedef LiftFold = ({
  Rect rect,
  double from,
  double to,
  int after,
  String text,
});

/// Where the stairs, the line and the numbers of an exercise are. [points] are
/// oldest first and not empty.
///
/// The stairs, the line and the months are worked out once, [choose] only
/// places the numbers again around another workout.
class LiftLayout {
  LiftLayout({
    required List<LiftPoint> points,
    required DateTime today,
    required Size size,
    required int shown,
    required bool picked,
    required String Function(double step, {required bool long}) text,
    required Size Function(String text, {required bool bold}) measure,
    bool condense = false,
  }) : this._(
         _Geometry(points, today, size, text, measure, condense),
         shown,
         picked,
       );

  LiftLayout._(this._geometry, this.shown, this.picked) {
    _placeLabels();
  }

  /// The same chart with another workout under the dot.
  LiftLayout choose(int shown, {required bool picked}) =>
      shown == this.shown && picked == this.picked
      ? this
      : LiftLayout._(_geometry, shown, picked);

  /// Whether both show the same stairs and line.
  bool sameGround(LiftLayout other) => identical(_geometry, other._geometry);

  final _Geometry _geometry;

  /// The workout the dot stands on.
  final int shown;

  /// Whether it was picked, which shows a line through it.
  final bool picked;

  static const dotRadius = 6.5;

  /// Less than this for each workout, and only the best of each period is
  /// drawn.
  static const roomPerPoint = 3.0;

  /// The newest step is at least this wide, so that it is seen.
  static const newestStep = 28.0;

  final labels = <LiftLabel>[];

  List<LiftPoint> get points => _geometry.points;
  Size get size => _geometry.size;

  /// One for each row of workouts with the same number, left to right.
  List<Rect> get steps => _geometry.steps;

  /// The step of each workout.
  List<int> get stepOfPoint => _geometry.stepOfPoint;
  List<LiftLabel> get months => _geometry.months;
  bool get condensed => _geometry.condensed;
  bool get hasLine => _geometry.hasLine;
  int get split => _geometry.split;

  /// The long times without the exercise, left to right.
  List<LiftFold> get folds => _geometry.folds;

  /// Its text when there is one after the workout [index].
  String? breakAfter(int index) => folds
      .where((fold) => fold.after == index)
      .map((fold) => fold.text)
      .firstOrNull;

  /// The stairs and the two parts of the line, dark before the timeframe.
  Path get stairs => _geometry.stairs;
  Path get darkLine => _geometry.darkLine;
  Path get lightLine => _geometry.lightLine;

  double x(int index) => _geometry.x(index);
  Offset at(int index) => _geometry.at(index);

  Rect get chosenStep => steps[stepOfPoint[shown]];

  double? get cursor => picked ? at(shown).dx : null;

  int nearest(double dx) {
    var best = 0;
    for (var i = 1; i < points.length; i++) {
      if ((at(i).dx - dx).abs() < (at(best).dx - dx).abs()) best = i;
    }
    return best;
  }

  /// The chosen step first, so that it always gets its number if there is room.
  /// Where only periods are drawn no step stands for one workout.
  void _placeLabels() {
    final base = _geometry.base;
    final chosen = condensed ? null : stepOfPoint[shown];
    final dot = at(shown);
    final line = cursor;
    if (chosen != null) {
      final value = _geometry.valueOfStep(chosen);
      final label =
          _geometry.fit(
            chosen,
            _geometry.text(value, long: true),
            bold: true,
            within: true,
            taken: labels,
            dot: dot,
            line: line,
          ) ??
          _geometry.fit(
            chosen,
            _geometry.text(value, long: false),
            bold: true,
            taken: labels,
            dot: dot,
            line: line,
          );
      if (label != null) labels.add(label);
    }
    for (var index = 0; index < steps.length; index++) {
      final wanted = base[index];
      if (index == chosen || wanted == null) continue;
      final label = _geometry.free(wanted.rect, labels, dot, line)
          ? wanted
          : _geometry.fit(
              index,
              wanted.text,
              bold: false,
              within: true,
              taken: labels,
              dot: dot,
              line: line,
            );
      if (label != null) labels.add(label);
    }
  }
}

class _Geometry {
  _Geometry(
    this.points,
    this.today,
    this.size,
    this.text,
    this._measure,
    bool condense,
  ) : condensed =
          condense && points.length * LiftLayout.roomPerPoint > size.width {
    _drawPoints();
    _range();
    _fold();
    _stairs();
    _line();
    _placeFolds();
    _placeMonths();
  }

  final List<LiftPoint> points;
  final DateTime today;

  /// Of the stairs and the line, without the months below.
  final Size size;
  final bool condensed;

  /// The number of a step, with its unit when [long].
  final String Function(double step, {required bool long}) text;
  final Size Function(String text, {required bool bold}) _measure;
  final _sizes = <(String, bool), Size>{};

  Size measure(String text, {required bool bold}) =>
      _sizes[(text, bold)] ??= _measure(text, bold: bold);

  /// What the stairs and the line are drawn from: each workout, or the best of
  /// each period, and the day of that best line value.
  final drawn = <LiftPoint>[];
  final lineDays = <DateTime>[];
  final drawnOfPoint = <int>[];

  final steps = <Rect>[];
  final _firstOfStep = <int>[];
  final stepOfPoint = <int>[];
  final months = <LiftLabel>[];
  final _vertices = <Offset>[];
  final _joined = <bool>[];
  final darkLine = Path();
  final lightLine = Path();
  late final stairs = () {
    final path = Path();
    for (final step in steps) {
      path.addRect(step);
    }
    return path;
  }();

  final folds = <LiftFold>[];

  /// The times that are folded, oldest first.
  final _breaks = <_Break>[];

  /// What lies between them. The one before a break has its index.
  final _runs = <_Run>[];
  late double _foldWidth;

  late final double _low;
  late final double _high;
  late double _dayWidth;
  late final int _span = daysBetween(points.first.date, today);

  bool get hasLine => points.length > 1 && points.first.line != null;

  /// The line is dark up to here and white from here on.
  late final int split = () {
    final first = drawn.indexWhere((point) => point.inFrame);
    return first < 0 ? drawn.length - 1 : max(0, first - 1);
  }();

  void _drawPoints() {
    if (!condensed) {
      drawn.addAll(points);
      lineDays.addAll(points.map((point) => point.date));
      drawnOfPoint.addAll(List.generate(points.length, (index) => index));
      return;
    }
    var next = 0;
    for (final period in periodsOf(points.first.date, today)) {
      final from = next;
      while (next < points.length &&
          daysBetween(points[next].date, period.to) >= 0) {
        next++;
      }
      if (next == from) continue;
      final own = points.sublist(from, next);
      var top = own.first;
      for (final point in own) {
        if ((point.line ?? point.step) >= (top.line ?? top.step)) top = point;
      }
      drawnOfPoint.addAll(List.filled(own.length, drawn.length));
      lineDays.add(top.date);
      drawn.add(
        LiftPoint(
          date: own.first.date,
          step: own.map((point) => point.step).reduce(max),
          line: top.line,
          inFrame: own.any((point) => point.inFrame),
        ),
      );
    }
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

  /// The break right after a drawn workout or period.
  _Break? _breakAfter(int index) =>
      _breaks.where((rest) => drawnOfPoint[rest.after] == index).firstOrNull;

  bool _sameStep(int a, int b) =>
      drawn[a].gapFrom == null &&
      _breakAfter(a) == null &&
      text(drawn[a].step, long: false) == text(drawn[b].step, long: false);

  /// Folds every break that would take more room than its fold. That makes the
  /// rest wider, and so maybe another break too.
  void _fold() {
    final all = _allBreaks();
    while (true) {
      _scale();
      final wide = all
          .where((rest) => rest.days * _dayWidth > _widestFold)
          .toList();
      if (wide.isEmpty) return;
      all.removeWhere(wide.contains);
      _breaks
        ..addAll(wide)
        ..sort((a, b) => a.after - b.after);
    }
  }

  /// Six weeks are a break, unless the exercise is always done that rarely.
  /// Half a year is one in any case.
  List<_Break> _allBreaks() {
    final gaps = [
      for (var i = 1; i < points.length; i++)
        daysBetween(points[i - 1].date, points[i].date),
    ]..sort();
    final usual = gaps.isEmpty ? 0 : gaps[gaps.length ~/ 2];
    final least = min(182, max(42, 4 * usual));
    return [
      for (var i = 0; i < points.length; i++)
        if (points[i].gapFrom == null)
          _Break(
            after: i,
            from: points[i].date,
            to: i + 1 < points.length ? points[i + 1].date : today,
          ),
    ].where((rest) => rest.days >= least).toList();
  }

  static const _widestFold = 46.0;

  /// The stairs reach this far below a fold, so that the workout just before it
  /// is seen.
  static const _beforeFold = 3.0;

  /// Shares the width between the folds and the times between them, by their
  /// days, but each is wide enough for a number.
  void _scale() {
    _foldWidth = _breaks.isEmpty
        ? 0
        : min(_widestFold, size.width * 0.45 / _breaks.length);
    _runs
      ..clear()
      ..addAll([
        for (var i = 0; i <= _breaks.length; i++)
          if (i == 0 || _breaks[i - 1].after + 1 < points.length)
            _Run(
              i == 0 ? points.first.date : _breaks[i - 1].to,
              i < _breaks.length ? _breaks[i].from : today,
            ),
      ]);
    final width = size.width - _foldWidth * _breaks.length;
    final least = min(LiftLayout.newestStep, width / _runs.length);
    final open = [..._runs];
    var left = width;
    while (true) {
      final days = open.fold(0, (sum, run) => sum + run.days);
      _dayWidth = days > 0 ? left / days : 0;
      final narrow = open.where((run) => run.days * _dayWidth < least).toList();
      if (narrow.isEmpty || narrow.length == open.length) break;
      for (final run in narrow) {
        run.width = least;
        left -= least;
      }
      open.removeWhere(narrow.contains);
    }
    for (final run in open) {
      run.width = _dayWidth > 0 ? run.days * _dayWidth : left / open.length;
    }
    var at = 0.0;
    for (final run in _runs) {
      run.left = at;
      at += run.width + _foldWidth;
    }
    _widenNewest(_runs.last);
  }

  /// The time ends at today, or further right where the newest step would be
  /// too narrow to see it: often it is from today.
  void _widenNewest(_Run run) {
    var newest = drawn.length - 1;
    while (newest > 0 && _sameStep(newest - 1, newest)) {
      newest--;
    }
    final days = daysBetween(run.from, drawn[newest].date);
    if (days <= 0) return;
    final number = measure(text(drawn.last.step, long: false), bold: true);
    final room = min(
      run.width / 2,
      max(LiftLayout.newestStep, number.width + 12),
    );
    run.dayWidth = min(run.dayWidth, (run.width - room) / days);
  }

  double _timeX(DateTime date) {
    final index = max(
      0,
      _runs.lastIndexWhere((run) => !run.from.isAfter(date)),
    );
    final run = _runs[index];
    if (!date.isAfter(run.to) || index >= _breaks.length) {
      return run.left + daysBetween(run.from, date) * run.dayWidth;
    }
    final rest = _breaks[index];
    final share = daysBetween(rest.from, date) / rest.days;
    return run.left + run.width + _foldWidth * min(1, share);
  }

  void _placeFolds() {
    for (final (index, rest) in _breaks.indexed) {
      final before = steps[stepOfPoint[rest.after]];
      final next = rest.after + 1 < points.length
          ? steps[stepOfPoint[rest.after + 1]].top
          : before.top;
      folds.add((
        rect: Rect.fromLTRB(
          before.right,
          min(before.top, next),
          _runs[index].left + _runs[index].width + _foldWidth,
          size.height,
        ),
        from: before.top,
        to: next,
        after: rest.after,
        text: breakText(rest.from, rest.to),
      ));
    }
  }

  /// Where a workout is across the chart. Workouts of one day alone are spread
  /// over the whole width.
  double x(int index) => _span > 0
      ? _timeX(points[index].date)
      : size.width * (index + 0.5) / points.length;

  double _y(double value) => _high == _low
      ? size.height / 2
      : size.height - (value - _low) / (_high - _low) * (size.height - 10);

  /// Kept inside so that a dot is not cut.
  double _inside(double x) => 1 + x * (size.width - 8) / size.width;

  /// Where the dot of a workout goes: on the line, or without one on its part
  /// of the stairs.
  Offset at(int index) =>
      Offset(_atX(index), _y(points[index].line ?? points[index].step));

  double _atX(int index) {
    if (points.length == 1) return size.width / 2;
    // The latest one is not left of the step that was widened for it.
    if (hasLine) {
      final own = _inside(x(index));
      if (index + 1 < points.length) return own;
      final left = steps[stepOfPoint[index]].left + LiftLayout.dotRadius;
      return max(own, min(left, _inside(size.width)));
    }
    final next = _breaks.any((rest) => rest.after == index)
        ? steps[stepOfPoint[index]].right
        : index + 1 < points.length
        ? x(index + 1)
        : steps.isEmpty
        ? size.width
        : steps.last.right;
    return ((x(index) + next) / 2).clamp(
      LiftLayout.dotRadius,
      size.width - LiftLayout.dotRadius,
    );
  }

  double valueOfStep(int step) => drawn[_firstOfStep[step]].step;

  void _stairs() {
    final stepOfDrawn = <int>[];
    for (var i = 0; i < drawn.length; i++) {
      if (i == 0 || !_sameStep(i - 1, i)) _firstOfStep.add(i);
      stepOfDrawn.add(_firstOfStep.length - 1);
    }
    double start(int drawnIndex) => _span > 0
        ? _timeX(drawn[drawnIndex].date)
        : size.width * drawnIndex / drawn.length;
    for (final (index, first) in _firstOfStep.indexed) {
      final last = index + 1 < _firstOfStep.length;
      final next = last ? start(_firstOfStep[index + 1]) : size.width;
      final gap =
          drawn[(last ? _firstOfStep[index + 1] : drawn.length) - 1].gapFrom;
      final left = index == 0 ? 0.0 : start(first);
      final rest = _breakAfter(
        (last ? _firstOfStep[index + 1] : drawn.length) - 1,
      );
      steps.add(
        Rect.fromLTRB(
          left,
          _y(drawn[first].step),
          rest != null
              ? _runs[_breaks.indexOf(rest)].right + _beforeFold
              : gap == null
              ? next
              : min(next, _timeX(gap)),
          size.height,
        ),
      );
    }
    stepOfPoint.addAll([for (final own in drawnOfPoint) stepOfDrawn[own]]);
  }

  void _line() {
    if (!hasLine) return;
    for (var i = 0; i < drawn.length; i++) {
      _vertices.add(
        condensed
            ? Offset(_inside(_timeX(lineDays[i])), _y(drawn[i].line!))
            : at(i),
      );
      _joined.add(
        i > 0 && drawn[i - 1].gapFrom == null && _breakAfter(i - 1) == null,
      );
    }
    // It begins at the first and ends at the latest workout, also where those
    // were not the best of their periods.
    final first = at(0);
    var lead = 0;
    if (condensed && first.dx < _vertices.first.dx) {
      _vertices.insert(0, first);
      _joined.insert(0, false);
      _joined[1] = true;
      lead = 1;
    }
    final latest = at(points.length - 1);
    if (condensed && latest.dx > _vertices.last.dx) {
      _vertices.add(latest);
      _joined.add(true);
    }
    for (var i = 0; i < _vertices.length; i++) {
      final path = split > 0 && i <= split + lead ? darkLine : lightLine;
      final to = _vertices[i];
      // A workout between two gaps still shows as a point of the line.
      final alone =
          !_joined[i] && (i + 1 == _vertices.length || !_joined[i + 1]);
      if (alone) {
        path
          ..moveTo(to.dx, to.dy)
          ..lineTo(to.dx, to.dy);
      }
      if (!_joined[i]) continue;
      final from = _vertices[i - 1];
      path
        ..moveTo(from.dx, from.dy)
        ..lineTo(to.dx, to.dy);
    }
  }

  /// The numbers as they lie without a dot or a chosen workout.
  late final List<LiftLabel?> base = () {
    final taken = <LiftLabel>[];
    return [
      for (var index = 0; index < steps.length; index++)
        () {
          // Too narrow for any number, and not worth measuring.
          if (steps[index].width < 8) return null;
          final label = fit(
            index,
            text(valueOfStep(index), long: false),
            bold: false,
            within: true,
            taken: taken,
          );
          if (label != null) taken.add(label);
          return label;
        }(),
    ];
  }();

  /// A number on step [index] that touches neither another one, the line nor an
  /// edge. [within] keeps it on its own step.
  LiftLabel? fit(
    int index,
    String number, {
    required bool bold,
    required List<LiftLabel> taken,
    bool within = false,
    Offset? dot,
    double? line,
  }) {
    final step = steps[index];
    final box = measure(number, bold: bold);
    if (within && step.width < box.width + 5) return null;
    final inset = min(6.0, max(0.0, (step.width - box.width) / 2));
    for (final wanted in [
      step.left + inset,
      if (line != null) ...[line + 5, line - 5 - box.width],
    ]) {
      final double right = max(1, size.width - box.width - 1);
      final left = wanted.clamp(1.0, right);
      if (within && (left < step.left || left + box.width > step.right)) {
        continue;
      }
      if (!_covered(left, left + box.width)) continue;
      // Just under the edge of the step, else lower to get past the dot.
      for (final below in const [5.0, 12.0]) {
        final rect = Offset(left, _top(left, left + box.width) + below) & box;
        if (free(rect, taken, dot, line)) {
          return (text: number, rect: rect, bold: bold);
        }
      }
    }
    return null;
  }

  /// The first step that reaches beyond [from].
  int _stepFrom(double from) {
    var low = 0;
    var high = steps.length;
    while (low < high) {
      final middle = (low + high) >> 1;
      steps[middle].right > from ? high = middle : low = middle + 1;
    }
    return low;
  }

  /// The lowest top of the stairs between two places, so that a number there is
  /// wholly on them.
  double _top(double from, double to) {
    var top = 0.0;
    for (var i = _stepFrom(from - 2); i < steps.length; i++) {
      if (steps[i].left >= to + 2) break;
      top = max(top, steps[i].top);
    }
    return top;
  }

  /// Whether there are stairs all the way, without a gap.
  bool _covered(double from, double to) {
    var reached = from;
    for (var i = _stepFrom(from); i < steps.length; i++) {
      if (steps[i].left > reached + 0.5) break;
      reached = steps[i].right;
      if (reached >= to - 0.5) return true;
    }
    return false;
  }

  bool free(Rect rect, List<LiftLabel> taken, Offset? dot, double? line) {
    if (rect.bottom > size.height - 1) return false;
    if (line != null && line > rect.left - 2 && line < rect.right + 2) {
      return false;
    }
    if (dot != null && rect.inflate(LiftLayout.dotRadius + 2).contains(dot)) {
      return false;
    }
    final wide = rect.inflate(3);
    if (taken.any((other) => other.rect.overlaps(wide))) return false;
    return !_crossed(wide);
  }

  bool _crossed(Rect rect) {
    var low = 0;
    var high = _vertices.length;
    while (low < high) {
      final middle = (low + high) >> 1;
      _vertices[middle].dx < rect.left ? low = middle + 1 : high = middle;
    }
    for (var i = max(1, low); i < _vertices.length; i++) {
      final (from, to) = (_vertices[i - 1], _vertices[i]);
      if (from.dx > rect.right) break;
      if (!_joined[i]) continue;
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
    final rests = _breakLabels();
    bool free(LiftLabel month) =>
        rests.every((rest) => !rest.rect.inflate(8).overlaps(month.rect));
    _monthsBetween(free);
    months.addAll(rests);
  }

  /// How long each break was, below its fold, the longest first.
  List<LiftLabel> _breakLabels() {
    final labels = <LiftLabel>[];
    final byLength = [...folds.indexed]
      ..sort((a, b) => _breaks[b.$1].days - _breaks[a.$1].days);
    for (final (_, fold) in byLength) {
      final box = measure(fold.text, bold: true);
      final double left = (fold.rect.center.dx - box.width / 2).clamp(
        0.0,
        max(0.0, size.width - box.width),
      );
      final rect = Offset(left, size.height + 6) & box;
      if (labels.every((other) => !other.rect.inflate(8).overlaps(rect))) {
        labels.add((text: fold.text, rect: rect, bold: true));
      }
    }
    return labels;
  }

  void _monthsBetween(bool Function(LiftLabel) isFree) {
    final days = daysBetween(points.first.date, today);
    for (final every in [
      if (days <= 366) ...[1, 2],
      if (days <= 731) ...[3, 6],
      ...[12, 24, 60, 120],
    ]) {
      months
        ..clear()
        ..addAll(_monthsEvery(every).where(isFree));
      // A few days can be without the start of a month.
      if (months.isEmpty) {
        final first = _monthOfFirst();
        if (isFree(first)) months.add(first);
        return;
      }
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
      if (_breaks.any((rest) => rest.holds(month))) continue;
      final name = every >= 12 ? '${month.year}' : _monthName(month);
      final box = measure(name, bold: false);
      final rect = Offset(_timeX(month), size.height + 6) & box;
      if (rect.right <= size.width) {
        yield (text: name, rect: rect, bold: false);
      }
    }
  }
}

/// The time between two workouts, or since the latest one.
class _Break {
  _Break({required this.after, required this.from, required this.to});

  /// The workout before it.
  final int after;
  final DateTime from;
  final DateTime to;
  late final int days = daysBetween(from, to);

  bool holds(DateTime day) => day.isAfter(from) && day.isBefore(to);
}

/// A time with workouts, between two breaks.
class _Run {
  _Run(this.from, this.to);
  final DateTime from;
  final DateTime to;
  late final int days = daysBetween(from, to);
  double left = 0;
  double get right => left + width;

  double _width = 0;
  double get width => _width;
  set width(double value) {
    _width = value;
    dayWidth = days > 0 ? value / days : 0;
  }

  double dayWidth = 0;
}
