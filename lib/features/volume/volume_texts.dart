import 'dart:math';

import '../../domain/insights.dart';
import '../../domain/muscle.dart';
import '../../domain/periods.dart';
import '../../domain/profile.dart';
import '../../domain/wording.dart';

/// The words of the volume page. Amounts come in as reps or as kg.
class VolumeTexts {
  const VolumeTexts({required this.unit, required this.weightUnit});
  final VolumeUnit unit;
  final WeightUnit weightUnit;

  bool get _weighs => unit == VolumeUnit.kg;

  /// Whole: an average has no use for decimals.
  String number(double value) =>
      numberText((_weighs ? weightIn(value, weightUnit) : value).round());

  /// `312 reps` or `18,340 kg`.
  String amount(double value) =>
      _weighs ? '${number(value)} ${weightUnit.name}' : repsCountText(value);

  /// `Back, reps a week, last 4 weeks`, or with [week] its dates. "All" is
  /// named by where it started, [since].
  String caption(
    double value, {
    required Timeframe frame,
    Muscle? muscle,
    MusclePart? part,
    String? week,
    DateTime? since,
  }) {
    final noun = _weighs
        ? weightUnit.name
        : (number(value) == '1' ? 'rep' : 'reps');
    final all = frame == Timeframe.all;
    // A period of "All" is an average too.
    final each = all || (week == null && frame.blocks > 1) ? ' a week' : '';
    final span =
        week ??
        (all
            ? (since == null ? 'since the start' : sinceMonthText(since))
            : 'last ${frame.label}');
    final name = part?.label ?? muscle?.label;
    return '${name == null ? '' : '$name, '}$noun$each, $span';
  }

  /// How the amount compares. Six months have no usual amount and name their
  /// busiest week instead.
  String verdict(
    VolumeReport report, {
    required Timeframe frame,
    required bool oneWeek,
  }) {
    final total = report.total;
    final trained = total.value > 0;
    if (total.usual == null && !oneWeek && frame == Timeframe.months6) {
      if (!trained) return verdictText(total.verdict, trained: false);
      final busiest = report.blocks.map((block) => block.value).reduce(max);
      return 'Busiest week ${amount(busiest)}';
    }
    if (report.period case final period? when !oneWeek && trained) {
      final busiest = report.blocks.map((block) => block.value).reduce(max);
      return 'Busiest ${period.name} ${amount(busiest)} a week';
    }
    return verdictText(total.verdict, trained: trained);
  }

  /// `usual 190 to 260`, or `usual 10,400 to 14,000 kg`.
  String usual(UsualRange range) {
    final low = number(range.low);
    final high = number(range.high);
    final span = low == high ? high : '$low to $high';
    return _weighs ? 'usual $span ${weightUnit.name}' : 'usual $span';
  }
}

/// `16 to 22 Dec`, `30 Nov to 6 Dec`. The year only for past years. A block of
/// "All" is named by its [period].
String weekText(VolumeBlock week, DateTime today, [PeriodUnit? period]) =>
    period == null
    ? dateSpanText(week.from, week.to, today)
    : periodText(week.from, week.to, period);
