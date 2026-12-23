import '../../domain/cover.dart';
import '../../domain/cover_spec.dart';
import '../../domain/history.dart';
import '../../domain/insights.dart';
import '../../domain/profile.dart';
import '../../domain/stores.dart';
import '../../domain/wording.dart';

/// Where the body weight ruler starts when nothing was ever entered.
const _firstBodyWeightKg = 70.0;

const _weekdays = [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
];
const _months = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

/// What the finish page shows, read once when it opens. Saving changes the
/// stores while the page is still on screen, and it must not change with them.
class FinishData {
  FinishData._({
    required this.workout,
    required this.summary,
    required this.isFirst,
    required this.unit,
    required this.weeklyGoal,
    required this.todayKg,
    required this.startKg,
  }) : cover = workout.cover;

  /// Null while no workout is running.
  static FinishData? read(AppStores stores) {
    if (stores.session.current == null) return null;
    final workout = stores.session.preview();
    final weights = stores.insights.bodyWeight(Timeframe.months6).entries;
    final latest = weights.lastOrNull;
    final now = stores.now();
    final isToday =
        latest != null &&
        latest.date.year == now.year &&
        latest.date.month == now.month &&
        latest.date.day == now.day;
    return FinishData._(
      workout: workout,
      summary: stores.insights.summary(workout),
      isFirst: stores.history.workouts.isEmpty,
      unit: stores.profile.profile?.unit ?? WeightUnit.kg,
      weeklyGoal: stores.profile.profile?.weeklyGoal ?? 3,
      todayKg: isToday ? latest.kg : null,
      startKg: latest?.kg ?? _firstBodyWeightKg,
    );
  }

  final PastWorkout workout;
  final WorkoutSummary summary;
  final CoverSpec cover;

  /// Nothing to compare with, and a medal of its own.
  final bool isFirst;
  final WeightUnit unit;
  final int weeklyGoal;

  /// The body weight already stored for today.
  final double? todayKg;
  final double startKg;

  /// `Tuesday 22 December`
  String get date {
    final day = workout.startedAt;
    return '${_weekdays[day.weekday - 1]} ${day.day} ${_months[day.month - 1]}';
  }

  /// `Change since 16 Dec`, or null without an earlier workout of this plan.
  String? get since {
    final day = summary.comparedWith;
    if (day == null || isFirst) return null;
    final month = _months[day.month - 1].substring(0, 3);
    final year = day.year < workout.startedAt.year ? ' ${day.year}' : '';
    return 'Change since ${day.day} $month$year';
  }

  /// The weight lifted by the first [sets] sets, as a number of [unit]. Null
  /// when the whole workout lifted none.
  String? liftedAfter(int sets) => _kgAfter(workout.setCount) == 0
      ? null
      : numberText(weightIn(_kgAfter(sets), unit).round());

  double _kgAfter(int sets) => workout.exercises
      .expand((exercise) => exercise.sets)
      .take(sets)
      .fold(0, (sum, set) => sum + set.reps * set.kg);
}
