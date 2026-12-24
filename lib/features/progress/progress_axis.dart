import 'dart:math' as math;

/// Where the times of a workout lie across a chart. Bars and lines share it, so
/// that one time is in one column everywhere.
///
/// [first] and [count] name the times that are shown, out of [total].
class ProgressAxis {
  const ProgressAxis({
    required this.first,
    required this.count,
    required this.total,
  });

  /// The window of [total] times that holds [chosen] and starts as close to
  /// [wanted] as it can.
  factory ProgressAxis.around({
    required int total,
    required int chosen,
    int? wanted,
  }) {
    final count = math.min(total, most);
    final last = total - count;
    var first = (wanted ?? last).clamp(0, last);
    if (chosen < first) first = chosen;
    if (chosen >= first + count) first = chosen - count + 1;
    return ProgressAxis(first: first, count: count, total: total);
  }

  /// How many times are shown at once. More of them would make the bars too
  /// thin to tell apart.
  static const most = 40;

  /// From the edge to the middle of the first and last column.
  static const _inset = 8.0;
  static const _widest = 16.0;
  static const _gap = 4.0;

  final int first;
  final int count;
  final int total;

  int get end => first + count;
  bool get isPaged => total > count;
  bool shows(int index) => index >= first && index < end;

  double _step(double width) => (width - 2 * _inset) / math.max(1, count - 1);

  /// The middle of the column of the time [index]. A single one is at the end.
  double xOf(int index, double width) =>
      count == 1 ? width - _inset : _inset + (index - first) * _step(width);

  /// The shown time whose column is closest to [dx].
  int indexAt(double dx, double width) => count == 1
      ? first
      : first + ((dx - _inset) / _step(width)).round().clamp(0, count - 1);

  double barWidth(double width) {
    if (count == 1) return _widest;
    final step = _step(width);
    return (step - math.min(_gap, step * 0.35)).clamp(1, _widest);
  }
}
