import 'calendar.dart';
import 'exercise.dart';
import 'insights.dart';
import 'periods.dart';
import 'plan.dart';
import 'profile.dart';

// Every formatted value on screen comes from here. F1 implements them,
// with the wording table of the design spec as test cases.

const helpsText = 'Helps, counts half';

/// The word for the estimated one-rep max.
const maxText = 'max';
const strengthMeasureText =
    'Max is what you could lift once, estimated from weight and reps';
const withBodyWeightText = 'Pull-ups and dips count your body weight';
const notYetText = 'Not yet';
const repeatFirstText = 'Repeat an exercise first';

const _kilogramsPerPound = 0.45359237;
const _minus = '−';
const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _months = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

const _weekdayNames = [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
];
const _monthNames = [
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

/// `3,834` or `12.5`: at most two decimals, no trailing zeros.
String numberText(num value) {
  final fixed = value.abs().toStringAsFixed(2);
  final dot = fixed.indexOf('.');
  final whole = fixed
      .substring(0, dot)
      .replaceAllMapped(RegExp(r'\B(?=(\d{3})+$)'), (_) => ',');
  final decimals = fixed.substring(dot).replaceFirst(RegExp(r'\.?0+$'), '');
  final text = '$whole$decimals';
  return value < 0 && text != '0' ? '$_minus$text' : text;
}

/// `1 set`, `12.5 sets`, `3 workouts`. Counts are whole or half.
String countText(num count, String noun) {
  final shown = (count * 2).round() / 2;
  return '${numberText(shown)} $noun${shown == 1 ? '' : 's'}';
}

/// `1 rep`, `1,240 reps`: volume, always whole (VO5).
String repsCountText(num reps) => countText(reps.round(), 'rep');

/// [kg] as a number of [unit].
double weightIn(double kg, WeightUnit unit) =>
    unit == WeightUnit.lb ? kg / _kilogramsPerPound : kg;

/// A training weight as the number that is shown: in lb to the nearest 0.5, in
/// kg to the nearest 0.25 (UN5). Everything that shows one uses this. It is for
/// looking and for stepping from: the stored weight stays as it is (UN1).
double shownWeight(double kg, WeightUnit unit) {
  final parts = unit == WeightUnit.lb ? 2 : 4;
  return (weightIn(kg, unit) * parts).round() / parts;
}

/// How much a weight changed, as the difference of what is shown for both.
double shownWeightChange(double fromKg, double toKg, WeightUnit unit) =>
    shownWeight(toKg, unit) - shownWeight(fromKg, unit);

/// An estimate as it is shown: a whole number of [unit].
int shownEstimate(double kg, WeightUnit unit) => weightIn(kg, unit).round();

/// `76 kg`: an estimate has no use for decimals.
String wholeWeightText(double kg, WeightUnit unit) =>
    '${numberText(shownEstimate(kg, unit))} ${unit.name}';

/// The [change] between two shown numbers of one exercise: `+2 kg`, `−2 kg`,
/// or `Same` when both are written the same. Never a percent (HI5).
String shownChangeText(num change, WeightUnit unit) => change == 0
    ? 'Same'
    : '${_sign(change)}${numberText(change.abs())} ${unit.name}';

/// How the estimate of one exercise changed, as the difference of the two
/// numbers that are shown for it (HI5).
String estimateChangeText(double fromKg, double toKg, WeightUnit unit) =>
    shownChangeText(
      shownEstimate(toKg, unit) - shownEstimate(fromKg, unit),
      unit,
    );

/// A shown weight, `62.5`. On a bodyweight exercise it is `+12.5`, because it
/// comes on top of the body.
String loadText(double shown, Equipment? equipment) {
  final added = equipment == Equipment.bodyweight && shown > 0;
  return '${added ? '+' : ''}${numberText(shown)}';
}

/// `62.5 kg`, `137.5 lb`, or `+12.5 kg` on a bodyweight [equipment].
String weightText(
  double kg,
  WeightUnit unit, {
  bool withUnit = true,
  Equipment? equipment,
}) {
  final number = loadText(shownWeight(kg, unit), equipment);
  return withUnit ? '$number ${unit.name}' : number;
}

/// `78.0 kg`. Body weight always has one decimal.
String bodyWeightText(double kg, WeightUnit unit, {bool withUnit = true}) {
  final fixed = weightIn(kg, unit).toStringAsFixed(1);
  return withUnit ? '$fixed ${unit.name}' : fixed;
}

/// `2 of 3 sets`
// policy: allow-public-api redesign contract
String partSetsText(int part, int total) =>
    '${numberText(part)} of ${countText(total, 'set')}';

/// `8`, or `8 to 12` for an exercise that climbs up to [top].
String repsText(int reps, int? top) =>
    top == null || top <= reps ? '$reps' : '$reps to $top';

/// What "Goal" says of a set: `80 kg × 8`, `8 reps`, or for an exercise that
/// climbs `8 to 12 reps`.
String goalText(
  SetEntry set,
  WeightUnit unit, {
  required int reps,
  int? top,
  Equipment? equipment,
}) => top == null || top <= reps
    ? setText(set.copyWith(reps: reps), unit, equipment: equipment)
    : '${repsText(reps, top)} reps';

/// `4 × 8, 62.5 kg`, or `8, 8, 8, 7 reps, 62.5 kg`. [planned] writes cardio as
/// `10 min`. With [topReps] the reps are a range: `4 × 8 to 12, 80 kg`.
String setsText(
  List<SetEntry> sets,
  WeightUnit unit, {
  bool planned = false,
  Equipment? equipment,
  int? topReps,
}) {
  if (sets.isEmpty) return '';
  // Short texts are about the normal sets.
  sets = shownSets(sets);
  if (sets.any((set) => set.seconds > 0)) {
    return _cardioText(sets, planned: planned);
  }
  if (sets.length == 1) {
    final single = setText(sets.single, unit, equipment: equipment);
    if (topReps == null || topReps <= sets.single.reps) return single;
    final range = repsText(sets.single.reps, topReps);
    return sets.single.kg == 0
        ? '$range reps'
        : '${weightText(sets.single.kg, unit, equipment: equipment)} × $range';
  }

  String weight(double kg) => weightText(kg, unit, equipment: equipment);
  final weights = sets.map((set) => weight(set.kg)).toSet();
  if (weights.length > 1) {
    final top = sets.map((set) => set.kg).reduce((a, b) => a > b ? a : b);
    return '${countText(sets.length, 'set')}, up to ${weight(top)}';
  }
  final sameReps = sets.every((set) => set.reps == sets.first.reps);
  final reps = sameReps
      ? '${sets.length} × ${repsText(sets.first.reps, topReps)}'
      : '${sets.map((set) => set.reps).join(', ')} reps';
  return sets.first.kg == 0 ? reps : '$reps, ${weights.single}';
}

/// The sets of a plan without their weights: `4 × 8`, `3 sets` when the reps
/// differ, or the time of cardio. With [topReps] the reps are a range.
String planText(List<SetEntry> sets, {int? topReps}) {
  if (sets.isEmpty) return '';
  sets = shownSets(sets);
  if (sets.any((set) => set.seconds > 0)) {
    return _cardioText(sets, planned: true);
  }
  final reps = sets.first.reps;
  return sets.every((set) => set.reps == reps)
      ? '${sets.length} × ${repsText(reps, topReps)}'
      : countText(sets.length, 'set');
}

/// `40 kg × 8`, or `10:24, level 5`. [planned] writes cardio as `10 min`.
String setText(
  SetEntry set,
  WeightUnit unit, {
  bool planned = false,
  Equipment? equipment,
}) {
  if (set.seconds > 0) return _cardioText([set], planned: planned);
  if (set.kg == 0) return countText(set.reps, 'rep');
  return '${weightText(set.kg, unit, equipment: equipment)} × ${set.reps}';
}

String _cardioText(List<SetEntry> sets, {required bool planned}) {
  final seconds = sets.fold(0, (sum, set) => sum + set.seconds);
  if (planned) return hoursText((seconds / 60).round());

  final time = clockText(Duration(seconds: seconds));
  final level = sets.first.level;
  final sameLevel = sets.every((set) => set.level == level);
  return level > 0 && sameLevel ? '$time, level $level' : time;
}

/// `Today`, `Yesterday`, `Sat 19 Dec`.
String dayText(DateTime day, DateTime today) {
  // UTC has no days of 23 or 25 hours.
  final age = DateTime.utc(
    today.year,
    today.month,
    today.day,
  ).difference(DateTime.utc(day.year, day.month, day.day)).inDays;
  if (age == 0) return 'Today';
  if (age == 1) return 'Yesterday';

  final date = '${day.day} ${_months[day.month - 1]}';
  if (day.year < today.year) return '$date ${day.year}';
  return '${_weekdays[day.weekday - 1]} $date';
}

/// The year only for past years, as everywhere.
String _year(DateTime day, DateTime today) =>
    day.year < today.year ? ' ${day.year}' : '';

/// `Monday`
String weekdayName(DateTime day) => _weekdayNames[day.weekday - 1];

/// `Mon`
String shortWeekdayName(DateTime day) => _weekdays[day.weekday - 1];

/// `Dec`
String shortMonthName(DateTime day) => _months[day.month - 1];

/// `December`
String monthName(DateTime day) => _monthNames[day.month - 1];

/// `December`, or `December 2025`.
String monthTitle(DateTime month, DateTime today) =>
    '${monthName(month)}${_year(month, today)}';

/// `9 Dec`: always a date, also for today and yesterday.
String dateText(DateTime day, DateTime today) =>
    '${day.day} ${_months[day.month - 1]}${_year(day, today)}';

/// `20 December`
String monthDayText(DateTime day, DateTime today) =>
    '${day.day} ${monthTitle(day, today)}';

/// `Wed 2 December`, what a day of a calendar is called.
String calendarDayText(DateTime day, DateTime today) =>
    '${_weekdays[day.weekday - 1]} ${monthDayText(day, today)}';

/// `Wednesday 16 December`
String longDayText(DateTime day, DateTime today) =>
    '${weekdayName(day)} ${monthDayText(day, today)}';

/// `7 to 13 Dec`, `30 Nov to 6 Dec`.
String dateSpanText(DateTime from, DateTime to, DateTime today) {
  final start = from.year != to.year
      ? dateText(from, today)
      : from.month != to.month
      ? '${from.day} ${_months[from.month - 1]}'
      : '${from.day}';
  return '$start to ${dateText(to, today)}';
}

/// `Last one today`, `Last one yesterday`, `Last one 3 December`, or without
/// a backup `Never saved`.
String lastBackupText(DateTime? day, DateTime today) {
  if (day == null) return 'Never saved';
  final when = switch (daysBetween(day, today)) {
    0 => 'today',
    1 => 'yesterday',
    _ => monthDayText(day, today),
  };
  return 'Last one $when';
}

/// A period of "All": `May 2026`, `Jan to Mar 2026` or `2024`.
String periodText(DateTime from, DateTime to, PeriodUnit unit) =>
    switch (unit) {
      PeriodUnit.month => '${monthName(from)} ${from.year}',
      PeriodUnit.year => '${from.year}',
      PeriodUnit.quarter when from.month == to.month =>
        '${monthName(from)} ${from.year}',
      PeriodUnit.quarter =>
        '${_months[from.month - 1]} to ${_months[to.month - 1]} ${to.year}',
    };

/// `since Aug 2025`, always with the year.
String sinceMonthText(DateTime from) =>
    'since ${_months[from.month - 1]} ${from.year}';

/// `14:20`
String timeOfDayText(DateTime time) =>
    '${'${time.hour}'.padLeft(2, '0')}:${'${time.minute}'.padLeft(2, '0')}';

/// `17 times since August`. The year is named when the first time was about a
/// year ago or more, so that the month cannot be taken for this year's.
String timesSinceText(int count, DateTime first, DateTime today) {
  final months = (today.year - first.year) * 12 + today.month - first.month;
  final year = months >= 11 ? ' ${first.year}' : '';
  return '${countText(count, 'time')} since ${monthName(first)}$year';
}

/// The best of one exercise on one day, `60 kg × 8`, `12 reps` or
/// `10:24, level 5`.
String progressText(
  ExerciseProgress row,
  ProgressEntry entry,
  WeightUnit unit,
) => switch (row.measure) {
  ProgressMeasure.weight => setText(
    entry.best,
    unit,
    equipment: row.exercise.equipment,
  ),
  // Only a line of weights has gaps, so there is a number.
  ProgressMeasure.reps => countText(entry.value!, 'rep'),
  ProgressMeasure.time => setsText([
    for (final set in entry.sets)
      SetEntry.cardio(
        seconds: set.seconds,
        level: row.exercise.logsLevel ? set.level : 0,
      ),
  ], unit),
};

/// What a change over [frame] is measured in. Six months name the month the
/// data starts in, unless it reaches back further than that. "All" names the
/// month the data starts in, or for past years the year.
String changeSpanText(Timeframe frame, DateTime? from, DateTime today) {
  if (frame == Timeframe.all) {
    if (from == null) return 'since the start';
    return from.year < today.year
        ? 'since ${from.year}'
        : 'since ${monthName(from)}';
  }
  if (frame != Timeframe.months6 ||
      from == null ||
      daysBetween(from, today) >= daysBack(frame)) {
    return 'in ${frame.label}';
  }
  return 'since ${monthName(from)}';
}

/// `Change since 16 Dec`, or without one day for all changes
/// `Change since last time`.
// policy: allow-public-api header of the past workout and of Finish
String changeSinceText(DateTime? day, DateTime today) =>
    'Change since ${day == null ? 'last time' : dateText(day, today)}';

/// `+0.3 kg in 7 days`, with a real minus.
String weightChangeText(double changeKg, WeightUnit unit, String span) {
  final amount = bodyWeightText(changeKg.abs(), unit, withUnit: false);
  if (double.parse(amount) == 0) return 'Same $span';
  return '${_sign(changeKg)}$amount ${unit.name} $span';
}

/// `+13%`, `−4%`, `Same`, or `Not yet` without a gain. Never `+0%` (GR6).
String percentText(double? percent) {
  if (percent == null) return notYetText;
  final whole = percent.round();
  if (whole == 0) return 'Same';
  return '${whole > 0 ? '+' : ''}${numberText(whole)}%';
}

/// `1:12`
String clockText(Duration duration) {
  final total = duration.isNegative ? 0 : duration.inSeconds;
  final seconds = '${total % 60}'.padLeft(2, '0');
  if (total < 3600) return '${total ~/ 60}:$seconds';
  final minutes = '${total ~/ 60 % 60}'.padLeft(2, '0');
  return '${total ~/ 3600}:$minutes:$seconds';
}

/// `2 h 46 min`
String hoursText(int minutes) {
  if (minutes < 60) return '$minutes min';
  final hours = '${numberText(minutes ~/ 60)} h';
  return minutes % 60 == 0 ? hours : '$hours ${minutes % 60} min';
}

/// `+2.5 kg`, `+1 rep`, `Same`, `First time`.
String changeText(ExerciseChange change, WeightUnit unit) {
  if (change.isFirstTime) return 'First time';
  final weight = shownWeightChange(
    change.previousKg,
    change.previousKg + change.kg,
    unit,
  );
  if (weight != 0) return shownChangeText(weight, unit);
  if (change.reps != 0) {
    return '${_sign(change.reps)}${countText(change.reps.abs(), 'rep')}';
  }
  final minutes = (change.seconds / 60).round();
  if (minutes != 0) return '${_sign(minutes)}${minutes.abs()} min';
  return 'Same';
}

String _sign(num value) => value < 0 ? _minus : '+';

/// `+5 reps`, `−1 rep` or `Same`.
// policy: allow-public-api the gain of the reps of an exercise
String repsChangeText(int change) =>
    change == 0 ? 'Same' : '${_sign(change)}${countText(change.abs(), 'rep')}';

/// [trained] is false when nothing was trained in the shown span.
String verdictText(UsualVerdict verdict, {bool trained = true}) =>
    switch (verdict) {
      UsualVerdict.more => 'More than usual',
      UsualVerdict.usual => 'Your usual amount',
      UsualVerdict.less => 'Less than usual',
      UsualVerdict.noComparison =>
        trained ? 'No comparison yet' : 'Not trained lately',
    };

/// The minutes of a plan: 60 s work plus rest per set, 3 min per exercise, rounded to
/// 5 minutes. A cardio set counts its planned time instead. 0 without
/// exercises, else at least 5.
int plannedMinutes(WorkoutPlan plan) {
  if (plan.exercises.isEmpty) return 0;
  var seconds = 0;
  for (final planned in plan.exercises) {
    final cardio = planned.exercise.kind == ExerciseKind.cardio;
    seconds += 180;
    for (final set in planned.sets) {
      seconds += cardio ? set.seconds : 60 + planned.restSeconds;
    }
  }
  final rounded = (seconds / 300).round() * 5;
  return rounded < 5 ? 5 : rounded;
}

/// How far a great jump is above the usual, `+9% in 6 weeks`.
String jumpText(double percent) => '+${percent.round()}% in 6 weeks';
