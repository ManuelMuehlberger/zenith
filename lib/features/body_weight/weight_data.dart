import '../../domain/breaks.dart';
import '../../domain/calendar.dart';
import '../../domain/insights.dart';
import '../../domain/profile.dart';
import '../../domain/stores.dart';
import '../../domain/wording.dart';

/// What the body weight page reads from the stores, once per change. The
/// numbers are in the unit of the profile.
class WeightData {
  WeightData({
    required this.report,
    required this.unit,
    required this.frame,
    required this.today,
  });

  factory WeightData.read(AppStores stores, Timeframe frame) => WeightData(
    report: stores.insights.bodyWeight(frame),
    unit: stores.profile.profile?.unit ?? WeightUnit.kg,
    frame: frame,
    today: stores.now(),
  );

  final BodyWeightReport report;
  final WeightUnit unit;
  final Timeframe frame;
  final DateTime today;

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

  /// The first entry that belongs to the timeframe.
  int get firstRecent {
    final since = report.changeSince;
    if (since == null) return 0;
    final index = entries.indexWhere((entry) => !entry.date.isBefore(since));
    return index < 0 ? 0 : index;
  }

  String amount(double value) => '${value.toStringAsFixed(1)} ${unit.name}';

  /// `+0.7 kg in 4 weeks`, or null with less than two entries.
  String? get changeText {
    final change = report.changeKg;
    if (change == null) return null;
    final span = changeSpanText(frame, report.changeSince, today);
    return weightChangeText(change, unit, span);
  }

  /// `Today`, `Yesterday`, `20 December`, with the year for past years.
  String dayOf(int index) {
    final day = entries[index].date;
    final age = daysBetween(day, today);
    if (age == 0) return 'Today';
    if (age == 1) return 'Yesterday';
    return monthDayText(day, today);
  }
}
