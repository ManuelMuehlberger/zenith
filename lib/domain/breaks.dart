import 'dart:math' as math;

import 'calendar.dart';
import 'wording.dart';

/// A long time without an entry, such as a workout or a body weight.
class TimeBreak {
  TimeBreak({required this.after, required this.from, required this.to});

  /// The place of the entry before it.
  final int after;
  final DateTime from;

  /// The day of the next entry, or today.
  final DateTime to;

  late final int days = daysBetween(from, to);

  /// `6 weeks`, `12 months`, `3 years`
  String get length {
    final months = (days / 30.44).round();
    if (days < 60) return countText(days ~/ 7, 'week');
    if (months < 24) return countText(months, 'month');
    return countText(months ~/ 12, 'year');
  }

  /// Whether [day] is inside, neither the first nor the last day.
  bool holds(DateTime day) => day.isAfter(from) && day.isBefore(to);
}

/// The days that make a break for something done on [dates], oldest first: six
/// weeks, unless entries are always that rare. Half a year is one in any case.
int breakDays(List<DateTime> dates) {
  final gaps = [
    for (var i = 1; i < dates.length; i++) daysBetween(dates[i - 1], dates[i]),
  ]..sort();
  // The shorter one of two, as the longer one can be the break itself.
  final usual = gaps.isEmpty ? 0 : gaps[(gaps.length - 1) ~/ 2];
  return math.min(182, math.max(42, 4 * usual));
}

/// The breaks between [dates], oldest first, and after the last one up to
/// [today]. Where [dates] are only some of all entries, [least] is the
/// [breakDays] of all of them.
List<TimeBreak> breaksIn(List<DateTime> dates, DateTime today, {int? least}) {
  final days = least ?? breakDays(dates);
  return [
    for (var i = 0; i < dates.length; i++)
      TimeBreak(
        after: i,
        from: dates[i],
        to: i + 1 < dates.length ? dates[i + 1] : today,
      ),
  ].where((rest) => rest.days >= days).toList();
}

/// A break on a [FoldedAxis], from [from] to [to] across it.
typedef AxisFold = ({TimeBreak rest, double from, double to, bool open});

/// The days from [start] to [end] across [width], on which each long time
/// without an entry of [dates] takes [fold] instead of its real length. The
/// other times share the rest by their days.
class FoldedAxis {
  /// [dates] are oldest first. A time between two breaks is at least [least]
  /// wide, the one after the last break [newest]. With [whole] all of them are
  /// whole numbers.
  FoldedAxis(
    this.start,
    this.end, {
    required List<DateTime> dates,
    required this.width,
    required double fold,
    double least = 0,
    double newest = 0,
    bool whole = false,
  }) : _days = math.max(0, daysBetween(start, end)) {
    final rests = [
      for (final rest in breaksIn(dates, end))
        if (_shown(rest) case (
          final a,
          final b,
        ) when b > a && (a > 0 || b < _days))
          (rest: rest, a: a, b: b, open: rest.after == dates.length - 1),
    ];
    var wide = math.min(fold, width * _mostFolded / math.max(1, rests.length));
    if (whole) wide = wide.floorToDouble();
    final runs = <({int a, int b, double least})>[
      for (var i = 0; i <= rests.length; i++)
        _run(rests, i, least: least, newest: newest),
    ];
    final widths = _share(runs, width - wide * rests.length);
    var taken = 0.0;
    for (var i = 0; i < runs.length; i++) {
      final left = (whole ? taken.roundToDouble() : taken) + wide * i;
      taken += widths[i];
      final right = (whole ? taken.roundToDouble() : taken) + wide * i;
      _knots
        ..add((runs[i].a, left))
        ..add((runs[i].b, right));
      if (i == rests.length) continue;
      folds.add((
        rest: rests[i].rest,
        from: right,
        to: right + wide,
        open: rests[i].open,
      ));
    }
  }

  /// Breaks never take more of the width than this together.
  static const _mostFolded = 0.45;

  final DateTime start;
  final DateTime end;
  final double width;
  final int _days;

  /// The breaks in sight, oldest first.
  final folds = <AxisFold>[];

  /// The day and the place where each time between the breaks begins and ends.
  final _knots = <(int, double)>[];

  /// The first and last day of a break that are in sight.
  (int, int) _shown(TimeBreak rest) => (
    math.max(0, daysBetween(start, rest.from)),
    math.min(_days, daysBetween(start, rest.to)),
  );

  /// The time before the break [i], or after the last one. It takes no room
  /// where the break goes on beyond the axis.
  ({int a, int b, double least}) _run(
    List<({TimeBreak rest, int a, int b, bool open})> rests,
    int i, {
    required double least,
    required double newest,
  }) {
    final a = i == 0 ? 0 : rests[i - 1].b;
    final b = i < rests.length ? rests[i].a : _days;
    final beyond =
        (i > 0 && rests[i - 1].open) ||
        (i == 0 && rests.isNotEmpty && rests[0].rest.from.isBefore(start));
    final wanted = i == rests.length ? newest : least;
    return (a: a, b: math.max(a, b), least: beyond ? 0 : wanted);
  }

  static List<double> _share(
    List<({int a, int b, double least})> runs,
    double room,
  ) {
    final widths = List.filled(runs.length, 0.0);
    final open = [for (var i = 0; i < runs.length; i++) i];
    var left = room;
    int days(int i) => runs[i].b - runs[i].a;
    while (true) {
      final all = open.fold(0, (sum, i) => sum + days(i));
      final narrow = [
        for (final i in open)
          if ((all > 0 ? days(i) * left / all : 0) < runs[i].least) i,
      ];
      if (narrow.isEmpty || narrow.length == open.length) {
        for (final i in open) {
          widths[i] = all > 0 ? days(i) * left / all : left / open.length;
        }
        return widths;
      }
      for (final i in narrow) {
        widths[i] = runs[i].least;
        left -= runs[i].least;
        open.remove(i);
      }
    }
  }

  /// Where [day] lies. Days before [start] lie left of 0.
  double placeOf(DateTime day) {
    final at = daysBetween(start, day);
    if (at < 0) return at / math.max(1, _days) * width;
    for (var i = 1; i < _knots.length; i++) {
      final ((a, from), (b, to)) = (_knots[i - 1], _knots[i]);
      if (b > a && at <= b) return from + (to - from) * (at - a) / (b - a);
    }
    return width;
  }

  /// The day at [place], in days after [start].
  double daysAt(double place) {
    for (var i = 1; i < _knots.length; i++) {
      final ((a, from), (b, to)) = (_knots[i - 1], _knots[i]);
      if (place <= to) {
        final share = to > from ? (place - from) / (to - from) : 1.0;
        return a + (b - a) * share.clamp(0.0, 1.0);
      }
    }
    return _days.toDouble();
  }
}
