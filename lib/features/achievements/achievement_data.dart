import '../../domain/calendar.dart';
import '../../domain/insights.dart';
import '../../domain/profile.dart';
import '../../domain/stores.dart';
import '../../domain/wording.dart';
import '../../ui/charts.dart';

/// The names of the weekly milestones.
const _numbers = {3: 'Three', 7: 'Seven'};

/// One medal with the words around it.
// policy: allow-public-api what the page and its sheet show.
class Award {
  const Award({
    required this.kind,
    required this.value,
    required this.unit,
    required this.caption,
    required this.title,
    this.when = '',
    this.progress,
  });
  final MedalKind kind;
  final String value;
  final String unit;

  /// Below the medal.
  final String caption;

  /// The heading of the sheet.
  final String title;

  /// The line below that heading. Empty for an open medal.
  final String when;

  /// How far an open medal is, 0 to 1. Null once it is reached.
  final double? progress;

  /// What a screen reader says for the medal.
  String get label => progress == null
      ? '$title, ${kind == MedalKind.record ? '$value $unit' : caption}'
      : '$value $unit${kind == MedalKind.weeks ? ' in a row' : ''}, $caption';
}

/// Records, weeks in a row and workouts, read once for each change.
// policy: allow-public-api the data of the achievements page.
class AchievementData {
  const AchievementData({
    required this.records,
    required this.weeks,
    required this.workouts,
  });

  factory AchievementData.read(AppStores stores) {
    final report = stores.insights.achievements();
    final today = stores.now();
    final unit = stores.profile.profile?.unit ?? WeightUnit.kg;
    return AchievementData(
      records: [
        for (final best in _latest(report.records)) _record(best, unit, today),
      ],
      weeks: [for (final row in report.weeksInARow) _weeks(row, today)],
      workouts: [for (final done in report.workouts) _workouts(done, today)],
    );
  }

  final List<Award> records;
  final List<Award> weeks;
  final List<Award> workouts;
}

/// The first record of each of the latest three workouts that had one.
Iterable<NewBest> _latest(List<NewBest> records) {
  final workouts = <DateTime, NewBest>{};
  for (final best in records) {
    workouts.putIfAbsent(best.date, () => best);
  }
  return workouts.values.take(3);
}

Award _record(NewBest best, WeightUnit unit, DateTime today) {
  final age = daysBetween(best.date, today);
  final day = switch (age) {
    0 => 'Today',
    1 => 'Yesterday',
    < 7 => weekdayName(best.date),
    _ => longDayText(best.date, today),
  };
  // Weight added to an exercise that was always done without (ST7).
  final before = best.previousKg == 0
      ? ''
      : ', up from ${weightText(best.previousKg, unit)}';
  return Award(
    kind: MedalKind.record,
    value: weightText(best.kg, unit, withUnit: false),
    unit: unit.name,
    caption: best.exercise.name,
    title: '${best.exercise.name}, new best',
    when: '$day$before',
  );
}

Award _weeks(Milestone row, DateTime today) => _milestone(
  row,
  today,
  kind: MedalKind.weeks,
  unit: 'weeks',
  title: '${_numbers[row.target] ?? row.target} weeks in a row',
);

Award _workouts(Milestone done, DateTime today) => _milestone(
  done,
  today,
  kind: MedalKind.workouts,
  unit: done.target == 1 ? 'workout' : 'workouts',
  title: done.target == 1 ? 'First workout' : countText(done.target, 'workout'),
);

Award _milestone(
  Milestone milestone,
  DateTime today, {
  required MedalKind kind,
  required String unit,
  required String title,
}) {
  final reached = milestone.reachedOn;
  return Award(
    kind: kind,
    value: numberText(milestone.target),
    unit: unit,
    title: title,
    caption: reached == null
        ? '${numberText(milestone.current)} of ${numberText(milestone.target)}'
        : dateText(reached, today),
    when: reached == null ? '' : longDayText(reached, today),
    progress: reached == null ? milestone.current / milestone.target : null,
  );
}
