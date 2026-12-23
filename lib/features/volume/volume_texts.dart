import 'dart:math';

import '../../domain/insights.dart';
import '../../domain/muscle.dart';
import '../../domain/profile.dart';
import '../../domain/wording.dart';

/// The words of the volume page. Amounts come in as sets or as kg.
class VolumeTexts {
  const VolumeTexts({required this.unit, required this.weightUnit});
  final VolumeUnit unit;
  final WeightUnit weightUnit;

  bool get _weighs => unit == VolumeUnit.kg;

  /// Half sets, whole weights: an average has no use for decimals.
  String number(double value) => numberText(
    _weighs ? weightIn(value, weightUnit).round() : (value * 2).round() / 2,
  );

  /// `39 sets` or `18,340 kg`.
  String amount(double value) =>
      _weighs ? '${number(value)} ${weightUnit.name}' : countText(value, 'set');

  /// `Back, sets a week, last 4 weeks`, or with [week] its dates.
  String caption(
    double value, {
    required Timeframe frame,
    Muscle? muscle,
    String? week,
  }) {
    final noun = _weighs
        ? weightUnit.name
        : (number(value) == '1' ? 'set' : 'sets');
    final each = week == null && frame.blocks > 1 ? ' a week' : '';
    final span = week ?? 'last ${frame.label}';
    return '${muscle == null ? '' : '${muscle.label}, '}$noun$each, $span';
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
    return verdictText(total.verdict, trained: trained);
  }

  /// `usual 24 to 33`, or `usual 10,400 to 14,000 kg`.
  String usual(UsualRange range) {
    final low = number(range.low);
    final high = number(range.high);
    final span = low == high ? high : '$low to $high';
    return _weighs ? 'usual $span ${weightUnit.name}' : 'usual $span';
  }
}

/// `16 to 22 Dec`, `30 Nov to 6 Dec`. The year only for past years.
String weekText(VolumeBlock week, DateTime today) {
  // Seen from a later year the wording leaves the weekday out.
  List<String> parts(DateTime day) =>
      dayText(day, DateTime(day.year + 1, 6)).split(' ');
  final from = parts(week.from);
  final to = parts(week.to);
  final year = week.to.year < today.year ? ' ${week.to.year}' : '';
  final start = from[1] == to[1] ? from[0] : '${from[0]} ${from[1]}';
  return '$start to ${to[0]} ${to[1]}$year';
}
