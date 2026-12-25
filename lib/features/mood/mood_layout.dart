/// Where the mouths stand on the page: in columns of time, the brightest on
/// top, and the better a column felt the higher it floats.
library;

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../domain/breaks.dart';
import '../../domain/calendar.dart';
import '../../domain/mood.dart';
import '../../ui/mood_mouths.dart';

/// The band of the hero the columns lie in, and the room at its sides.
const moodTop = 108.0;
const moodBottom = 384.0;
const moodSide = 16.0;

/// Where mouths that are not in the timeframe wait, left of the card.
const _away = -90.0;
const _awayY = 246.0;

class MoodColumn {
  const MoodColumn(this.bin, this.at, {this.afterBreak = false});
  final MoodBin bin;

  /// The middle of the column.
  final Offset at;

  /// Whether a long time without a mood, with no column of its own, lies before
  /// it.
  final bool afterBreak;
}

class MoodLayout {
  const MoodLayout(this.mouths, this.columns);

  /// One for each entry, in their order, also for those not shown.
  final List<Mouth> mouths;
  final List<MoodColumn> columns;

  /// The column closest to [x].
  MoodColumn? near(double x) {
    MoodColumn? best;
    for (final column in columns) {
      if (best == null || (column.at.dx - x).abs() < (best.at.dx - x).abs()) {
        best = column;
      }
    }
    return best;
  }
}

/// The place of [day] on the time axis of [span], in a card of [width].
double moodX(MoodSpan span, double days, double width) =>
    moodSide + (width - 2 * moodSide) * days / span.days;

MoodLayout floatLayout(MoodSpan span, List<MoodEntry> all, double width) {
  final bins = span.bins;
  final mouths = [
    for (var i = 0; i < all.length; i++)
      Mouth(
        mood: all[i].mood,
        x: _away,
        y: _awayY + (i % 9 - 4) * 12,
        width: 0,
        bend: 0,
        stroke: 0,
        opacity: 0,
      ),
  ];
  if (bins.isEmpty) return MoodLayout(mouths, const []);
  var xs = [
    for (final bin in bins)
      moodX(
        span,
        (daysBetween(span.start, bin.from) +
                daysBetween(span.start, bin.to) +
                1) /
            2,
        width,
      ),
  ];
  if (bins.length == 1) xs = [width / 2];
  var gap = bins.length < 2 ? 90.0 : width;
  for (var i = 1; i < xs.length; i++) {
    gap = math.min(gap, xs[i] - xs[i - 1]);
  }
  final mouth = (gap * 0.86).clamp(5.0, 60.0);
  final tallest = bins.map((b) => b.entries.length).reduce(math.max);
  final row = math.min(mouth * 0.8, 190 / tallest);
  final size = math.min(row, mouth * 0.62);
  final (lift, middle) = _heights(bins, row);
  final columns = <MoodColumn>[];
  final breaks = {
    for (final rest in breaksIn([for (final e in all) e.at], span.today))
      rest.after,
  };
  bool afterBreak(int c) =>
      c > 0 &&
      breaks.contains(bins[c - 1].entries.last) &&
      daysBetween(bins[c - 1].to, bins[c].from) > 1;
  for (var c = 0; c < bins.length; c++) {
    final bin = bins[c];
    final x = xs[c].clamp(mouth / 2 + 3, width - mouth / 2 - 3);
    final y = middle - (bin.mean - 3) * lift;
    columns.add(MoodColumn(bin, Offset(x, y), afterBreak: afterBreak(c)));
    final places = [...bin.entries]
      ..sort((a, b) {
        final byMood = all[b].mood - all[a].mood;
        return byMood != 0 ? byMood : a - b;
      });
    for (var k = 0; k < places.length; k++) {
      final mood = all[places[k]].mood;
      mouths[places[k]] = Mouth(
        mood: mood,
        x: x,
        y: y + (k - (places.length - 1) / 2) * row,
        width: mouth,
        bend: (mood - 3) / 2 * size * 0.95,
        stroke: math.min(9, size * 0.36),
      );
    }
  }
  return MoodLayout(mouths, columns);
}

/// How far a step of the mean lifts a column, and where the middle mood lies,
/// so that all columns fit the band.
(double, double) _heights(List<MoodBin> bins, double row) {
  var lift = 120.0;
  var low = 0.0;
  var high = 0.0;
  for (; lift > 6; lift -= 2) {
    low = double.infinity;
    high = double.negativeInfinity;
    for (final bin in bins) {
      final y = -(bin.mean - 3) * lift;
      final half = bin.entries.length * row / 2;
      low = math.min(low, y - half);
      high = math.max(high, y + half);
    }
    if (high - low <= moodBottom - moodTop - 20) break;
  }
  return (lift, (moodTop + moodBottom) / 2 - (low + high) / 2);
}
