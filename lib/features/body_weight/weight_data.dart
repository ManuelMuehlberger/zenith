import '../../domain/breaks.dart';
import '../../domain/calendar.dart';
import '../../domain/insights.dart';
import '../../domain/periods.dart';
import '../../domain/profile.dart';
import '../../domain/stores.dart';
import '../../domain/weight_points.dart';
import '../../domain/wording.dart';
import 'weight_scene.dart';

/// What the body weight page reads from the stores, once per change. The
/// numbers are in the unit of the profile.
class WeightData {
  WeightData({
    required this.report,
    required this.unit,
    required this.frame,
    required this.today,
    this.zoom,
  });

  factory WeightData.read(
    AppStores stores,
    Timeframe frame, {
    (DateTime, DateTime)? zoom,
  }) => WeightData(
    report: stores.insights.bodyWeight(frame),
    unit: stores.profile.profile?.unit ?? WeightUnit.kg,
    frame: frame,
    today: stores.now(),
    zoom: zoom,
  );

  final BodyWeightReport report;
  final WeightUnit unit;
  final Timeframe frame;
  final DateTime today;

  /// The days behind an average, instead of the timeframe.
  final (DateTime, DateTime)? zoom;

  /// Where the ruler starts for the first entry.
  static const _firstKg = 70.0;

  bool get _pounds => unit == WeightUnit.lb;

  /// One step for each tenth that is shown, in both units.
  double get step => 0.1;
  double get min => _pounds ? 44 : 20;
  double get max => _pounds ? 660 : 300;

  List<BodyWeightEntry> get entries => report.entries;

  /// What an untouched ruler stands on, and what saving it then stores, so
  /// that no value is converted back (UN1).
  double get startKg => report.latestKg ?? _firstKg;

  /// One decimal, inside the range of the ruler.
  double rounded(double value) => ((value * 10).round() / 10).clamp(min, max);

  double shown(double kg) => rounded(weightIn(kg, unit));

  double kgOf(double value) => value / weightIn(1, unit);

  late final List<double> values = [
    for (final entry in entries) shown(entry.kg),
  ];

  /// The long times without an entry.
  late final List<TimeBreak> breaks = breaksIn([
    for (final entry in entries) entry.date,
  ], today);

  /// All before the latest one, for the dots of the ruler.
  late final List<double> earlier = values.isEmpty
      ? const []
      : values.sublist(0, values.length - 1);

  /// Null without an entry from today.
  double? get todayValue {
    if (entries.isEmpty || daysBetween(entries.last.date, today) != 0) {
      return null;
    }
    return values.last;
  }

  /// The days that are shown.
  late final WeightWindow window = switch (zoom) {
    (final from, final to) => WeightWindow(
      from,
      to,
      entries: entries,
      breaks: breaks,
    ),
    null => WeightWindow.of(
      frame,
      today: today,
      entries: entries,
      breaks: breaks,
    ),
  };

  late final List<WeightPoint> _all = weightPoints(
    entries,
    breaks: breaks,
    step: window.step,
    today: today,
  );

  /// The days or averages that are shown, oldest first. Never empty with an
  /// entry.
  late final List<WeightPoint> points = [
    for (final point in _all)
      if (window.holds(point, today)) point,
  ];

  /// The shown point closest to [day], counted from today.
  int pointAt(double day) {
    var best = 0;
    double off(int index) => (points[index].age(today) + day).abs();
    for (var i = 1; i < points.length; i++) {
      if (off(i) < off(best)) best = i;
    }
    return best;
  }

  double _dayOf(DateTime date) => -daysBetween(date, today).toDouble();

  /// What the chart draws, with the point [selected], or else the latest.
  WeightScene scene(int? selected) {
    final chosen = points[selected ?? points.length - 1];
    final lines = <List<(double, double)>>[[]];
    for (final point in _all) {
      lines.last.add((-point.age(today), point.kg));
      if (_breakAfter(point) != null && point != _all.last) lines.add([]);
    }
    return WeightScene(
      from: _dayOf(window.from),
      to: _dayOf(window.to),
      entries: [for (final entry in entries) (_dayOf(entry.date), entry.kg)],
      lines: lines,
      single: window.step == WeightStep.day,
      breaks: [
        for (final rest in breaks.reversed)
          (_dayOf(rest.from), _dayOf(rest.to)),
      ],
      names: _names(),
      marker: (-chosen.age(today), chosen.kg),
    );
  }

  TimeBreak? _breakAfter(WeightPoint point) =>
      breaks.where((rest) => rest.from == point.last).firstOrNull;

  /// The break after the shown point [index].
  TimeBreak? breakAfter(int index) => _breakAfter(points[index]);

  /// Weekdays, dates, months or years, which stand below the chart.
  List<DayName> _names() {
    final (from, to) = (window.from, window.to);
    final length = daysBetween(from, to);
    DayName name(DateTime day, String text) => (day: _dayOf(day), text: text);
    bool rests(DateTime day) => breaks.any((rest) => rest.holds(day));
    if (window.step == WeightStep.day) {
      final parts = length < 8 ? length : _dates;
      return [
        for (var i = 0; i <= parts; i++)
          if (daysBefore(to, length - (parts == 0 ? 0 : length * i ~/ parts))
              case final day when !rests(day))
            name(
              day,
              daysBetween(day, today) == 0
                  ? 'Today'
                  : length < 8
                  ? shortWeekdayName(day)
                  : dateText(day, today),
            ),
      ];
    }
    final months = monthsSpanned(from, to);
    if (months > _mostMonths) {
      final every = ((to.year - from.year) / 6).ceil().clamp(1, 100);
      return [
        for (var year = to.year; year > from.year; year -= every)
          if (!rests(DateTime(year))) name(DateTime(year), '$year'),
      ].reversed.toList();
    }
    final every = (months / 6).ceil();
    return [
      for (var i = months - 1; i >= 0; i--)
        if (DateTime(to.year, to.month - i) case final first
            when i % every == 0 && !first.isBefore(from) && !rests(first))
          name(first, shortMonthName(first)),
    ];
  }

  /// The dates below single days, one less than are named.
  static const _dates = 3;

  /// Longer than this, the years are named.
  static const _mostMonths = 18;

  String amount(double value) => '${value.toStringAsFixed(1)} ${unit.name}';

  /// `+0.7 kg` and `in 4 weeks`, or null with less than two entries.
  (String, String)? get change {
    final change = report.changeKg;
    if (change == null) return null;
    return (
      weightChangeText(change, unit, '').trim(),
      changeSpanText(frame, report.changeSince, today),
    );
  }

  /// `Today`, `Wed 9 Dec`, or for an average `7 to 13 Dec, average`.
  String nameOf(int index) {
    final point = points[index];
    final time = switch (point.step) {
      WeightStep.day => null,
      WeightStep.week ||
      WeightStep.fortnight => dateSpanText(point.from, point.to, today),
      WeightStep.month => periodText(point.from, point.to, PeriodUnit.month),
      WeightStep.quarter => periodText(
        point.from,
        point.to,
        PeriodUnit.quarter,
      ),
      WeightStep.year => periodText(point.from, point.to, PeriodUnit.year),
    };
    return time == null ? dayText(point.from, today) : '$time, average';
  }
}
