import '../../domain/calculations_milestones.dart';
import '../../domain/calendar.dart';
import '../../domain/insights.dart';
import '../../domain/profile.dart';
import '../../domain/stores.dart';
import '../../domain/wording.dart';
import '../medals.dart';

/// What a medal is for, in the order of the cards.
// policy: allow-public-api what the pages and the sheet show.
enum AwardKind {
  record('New bests'),
  workouts('Workouts'),
  weeks('Weeks in a row'),
  bodyWeight(
    'Lifts and your body weight',
    'Your heaviest lift, compared with what you weigh',
  ),
  lifted('Weight lifted');

  const AwardKind(this.title, [this.note]);
  final String title;

  /// Says what the kind is for, where its title does not.
  final String? note;
}

/// Of two medals of the same day the rarer one is the newest.
const _rarestFirst = [
  AwardKind.bodyWeight,
  AwardKind.lifted,
  AwardKind.workouts,
  AwardKind.weeks,
  AwardKind.record,
];

/// One medal with the words around it, reached or the next open one.
// policy: allow-public-api what the pages and the sheet show.
class Award {
  const Award({
    required this.kind,
    required this.title,
    required this.value,
    required this.caption,
    this.unit = '',
    this.detail = '',
    this.look,
    this.day,
    this.line = '',
    this.about = '',
    this.big = '',
    this.under = '',
    this.gain,
    this.before,
    this.progress = 0,
    this.toGo = '',
    this.stripes = 24,
    this.needsWeight = false,
    this.exerciseId,
  });
  final AwardKind kind;

  /// The name on the top card and the heading of the sheet.
  final String title;

  /// The number on the medal or in the open ring, and what it counts.
  final String value;
  final String unit;

  /// Below the medal, with a second line.
  final String caption;
  final String detail;

  /// Null while the medal is open.
  final MedalLook? look;
  final DateTime? day;

  /// Below the name on the top card.
  final String line;

  /// Below the heading of the sheet.
  final String about;

  /// Below the medal in the sheet, large and small.
  final String big;
  final String under;

  /// How much a new best added, `+2.5 kg`.
  final String? gain;

  /// The new best before this one.
  final MedalLook? before;

  /// How far an open medal is, 0 to 1, and the stripes of its ring.
  final double progress;
  final int stripes;

  /// `74 to go`, of an open medal whose way can be counted.
  final String toGo;

  /// It stays open until there is a new body weight.
  final bool needsWeight;

  /// The exercise that reached a body weight medal.
  final String? exerciseId;

  bool get open => look == null;

  /// What a screen reader says for the medal alone.
  String get medalLabel => unit.isEmpty ? value : '$value $unit';

  /// Everything a tile shows.
  String get label => [
    if (open) 'Next',
    title,
    if (kind == AwardKind.record) 'new best',
    if (caption != title) caption,
    if (detail.isNotEmpty) detail,
  ].join(', ');
}

/// All medals, worked out from one report.
// policy: allow-public-api the data of the achievements pages.
class AchievementData {
  const AchievementData({
    required this.latest,
    required Map<AwardKind, List<Award>> reached,
    required Map<AwardKind, Award> next,
  }) : _reached = reached,
       _next = next;

  factory AchievementData.read(AppStores stores) {
    final report = stores.insights.achievements();
    return _Reader(
      stores,
      report: report,
      first: report.workouts.first.reachedOn,
    ).read();
  }

  /// The medals one workout reached, rarest first. New bests are not in it.
  static List<Award> reachedBy(AppStores stores, WorkoutMilestones reached) =>
      _Reader(stores, first: reached.first).reachedBy(reached);

  /// The medal of [best], the newest of its exercise, also of a workout that is
  /// not saved yet.
  static Award recordOf(AppStores stores, NewBest best) => _Reader(
    stores,
    first: null,
    report: stores.insights.achievements(),
  )._record(best, {best});

  /// The newest new best of each exercise, newest first.
  final List<Award> latest;
  final Map<AwardKind, List<Award>> _reached;
  final Map<AwardKind, Award> _next;

  /// Newest first.
  List<Award> reached(AwardKind kind) => _reached[kind] ?? const [];

  /// The next open medal. New bests have none.
  Award? next(AwardKind kind) => _next[kind];

  /// What the card of [kind] shows: the latest three new bests, or the last two
  /// reached and then the open one.
  List<Award> onCard(AwardKind kind) => kind == AwardKind.record
      ? latest.take(3).toList()
      : [...reached(kind).take(2).toList().reversed, ?next(kind)];

  /// The number of all reached ones, when the card does not show them all.
  int? more(AwardKind kind) {
    final all = reached(kind).length;
    final shown = onCard(kind).where((award) => !award.open).length;
    return all > shown ? all : null;
  }

  /// The medal reached last, null before the first. On the day of the first
  /// workout it is the one for that.
  Award? get newest {
    final workouts = reached(AwardKind.workouts);
    Award? newest;
    for (final kind in _rarestFirst) {
      final award = reached(kind).firstOrNull;
      if (award == null) continue;
      if (newest == null || daysBetween(newest.day!, award.day!) > 0) {
        newest = award;
      }
    }
    final first = workouts.length == 1 ? workouts.single : null;
    if (first != null && daysBetween(first.day!, newest!.day!) == 0) {
      return first;
    }
    return newest;
  }
}

/// Puts the words around the medals of a report.
class _Reader {
  _Reader(AppStores stores, {required this.first, this.report})
    : today = stores.now(),
      unit = stores.profile.profile?.unit ?? WeightUnit.kg,
      goal = stores.profile.profile?.weeklyGoal ?? 3;

  /// Null where only the medals of one workout are asked for.
  final AchievementReport? report;

  /// The day of the first workout.
  final DateTime? first;
  final DateTime today;
  final WeightUnit unit;
  final int goal;

  /// The day of the first new best of each exercise.
  late final _firstBests = {
    for (final best in report!.newBests) best.exercise.id: best.date,
  };

  AchievementData read() {
    final report = this.report!;
    final milestones = _milestones(report);
    final newest = report.records.toSet();
    final records = [for (final best in report.newBests) _record(best, newest)];
    return AchievementData(
      latest: [
        for (final (i, best) in report.newBests.indexed)
          if (newest.contains(best)) records[i],
      ],
      reached: {AwardKind.record: records, ..._reachedOf(milestones)},
      next: _nextOf(milestones),
    );
  }

  List<Award> reachedBy(WorkoutMilestones reached) => [
    for (final m in reached.timesBodyWeight) _bodyWeight(m),
    for (final m in reached.weightLifted) _lifted(m, liftedStep(m.target)),
    for (final m in reached.workouts) _workouts(m),
    for (final m in reached.weeksInARow) _weeks(m),
  ];

  /// The reached ones and the next open one of each kind, lowest first.
  Map<AwardKind, List<Award>> _milestones(AchievementReport report) => {
    AwardKind.workouts: [for (final m in report.workouts) _workouts(m)],
    AwardKind.weeks: [for (final m in report.weeksInARow) _weeks(m)],
    AwardKind.bodyWeight: [
      for (final m in report.timesBodyWeight) _bodyWeight(m),
    ],
    AwardKind.lifted: [
      for (final (i, m) in report.weightLifted.indexed) _lifted(m, i),
    ],
  };

  Map<AwardKind, List<Award>> _reachedOf(Map<AwardKind, List<Award>> all) => {
    for (final MapEntry(:key, :value) in all.entries)
      key: [
        for (final award in value.reversed)
          if (!award.open) award,
      ],
  };

  Map<AwardKind, Award> _nextOf(Map<AwardKind, List<Award>> all) => {
    for (final MapEntry(:key, :value) in all.entries)
      if (value.last.open) key: value.last,
  };

  /// `Today`, `Yesterday`, `19 Dec`.
  String _date(DateTime day) =>
      daysBetween(day, today) < 2 ? dayText(day, today) : dateText(day, today);

  /// `today`, `yesterday`, `Sat 19 Dec`, to stand after a weight.
  String _after(DateTime day) => daysBetween(day, today) < 2
      ? dayText(day, today).toLowerCase()
      : dayText(day, today);

  /// `since August`, with the year from about a year ago on.
  String _since(DateTime from) {
    final months = (today.year - from.year) * 12 + today.month - from.month;
    final year = months >= 11 ? ' ${from.year}' : '';
    return 'since ${monthName(from)}$year';
  }

  Award _record(NewBest best, Set<NewBest> latest) {
    final equipment = best.exercise.equipment;
    String weight(double kg) => weightText(kg, unit, equipment: equipment);
    String number(double kg) =>
        weightText(kg, unit, withUnit: false).replaceAll(',', '');
    final change = shownWeightChange(best.previousKg, best.kg, unit);
    return Award(
      kind: AwardKind.record,
      title: best.exercise.name,
      value: number(best.kg),
      unit: unit.name,
      caption: best.exercise.name,
      detail: _date(best.date),
      look: MedalLook.newBest(number(best.kg), count: best.count),
      // Without a weight before there is nothing to change from (ST7).
      before: best.previousKg == 0
          ? null
          : MedalLook.newBest(number(best.previousKg), count: best.count - 1),
      day: best.date,
      line: '${weight(best.kg)}, ${_after(best.date)}',
      about: latest.contains(best)
          ? '${countText(best.count, 'new best')} '
                '${_since(_firstBests[best.exercise.id] ?? best.date)}'
          : 'New best number ${best.count}',
      big: weight(best.kg),
      under: dayText(best.date, today),
      gain: '+${numberText(change)} ${unit.name}',
    );
  }

  Award _workouts(Milestone m) {
    final title = m.target == 1
        ? 'First workout'
        : countText(m.target, 'workout');
    final reached = m.reachedOn;
    if (reached == null) {
      return _openCount(
        AwardKind.workouts,
        m,
        title: title,
        unit: 'workouts',
        stripes: m.target <= 13 ? m.target : 24,
      );
    }
    final day = dayText(reached, today);
    final days = daysBetween(first!, reached);
    // A rate says little about a few weeks.
    final rate = days < 28
        ? null
        : '${numberText((m.target * 70 / days).round() / 10)} a week';
    return Award(
      kind: AwardKind.workouts,
      title: title,
      value: '${m.target}',
      unit: m.target == 1 ? 'workout' : 'workouts',
      caption: _date(reached),
      look: MedalLook.workouts(m.target),
      day: reached,
      line: day,
      about: m.target == 1 ? '' : _capital(_since(first!)),
      big: rate ?? day,
      under: rate == null ? '' : day,
    );
  }

  Award _weeks(Milestone m) {
    final title = '${m.target} weeks in a row';
    final reached = m.reachedOn;
    if (reached == null) {
      return _openCount(
        AwardKind.weeks,
        m,
        title: title,
        unit: 'weeks',
        stripes: m.target <= 52 ? m.target : 40,
      );
    }
    final start = daysBefore(mondayOf(reached), 7 * (m.target - 1));
    return Award(
      kind: AwardKind.weeks,
      title: title,
      value: '${m.target}',
      unit: 'weeks in a row',
      caption: _date(reached),
      look: MedalLook.weeks(m.target),
      day: reached,
      line: dayText(reached, today),
      about: '${countText(goal, 'workout')} or more each week',
      big: '${m.target} weeks',
      under: dateSpanText(start, reached, today),
    );
  }

  Award _openCount(
    AwardKind kind,
    Milestone m, {
    required String title,
    required String unit,
    required int stripes,
  }) => Award(
    kind: kind,
    title: title,
    value: '${m.target}',
    unit: unit,
    caption: '${numberText(m.current)} of ${numberText(m.target)}',
    progress: m.current / m.target,
    toGo: '${numberText(m.target - m.current)} to go',
    stripes: stripes,
  );

  Award _bodyWeight(BodyWeightMilestone m) {
    final quarters = (m.factor * 4).round();
    final look = MedalLook.bodyWeight(quarters);
    final title = switch (quarters) {
      2 => 'Half your body weight',
      3 => 'Three quarters of your body weight',
      4 => 'Your body weight',
      8 => 'Twice your body weight',
      _ => '${numberText(m.factor)} times your body weight',
    };
    final reached = m.reachedOn;
    if (reached == null) return _openBodyWeight(m, title, look.number);
    final weight = weightText(m.kg!, unit, equipment: m.exercise!.equipment);
    return Award(
      kind: AwardKind.bodyWeight,
      title: title,
      value: look.number,
      caption: m.exercise!.name,
      detail: weight,
      look: look,
      day: reached,
      line: '$weight, ${_after(reached)}',
      about: m.exercise!.name,
      exerciseId: m.exercise!.id,
      big: weight,
      under: dayText(reached, today),
    );
  }

  Award _openBodyWeight(BodyWeightMilestone m, String title, String number) {
    final needed = m.neededKg;
    final kg = m.kg ?? 0;
    return Award(
      kind: AwardKind.bodyWeight,
      title: title,
      value: number,
      caption: needed == null
          ? 'Needs your weight'
          : '${weightText(kg, unit, withUnit: false)} of '
                '${weightText(needed, unit)}',
      progress: needed == null ? 0 : kg / needed,
      toGo: needed == null ? '' : _bodyToGo(kg, needed),
      needsWeight: needed == null,
    );
  }

  /// Empty where it reads as reached, though it is a few grams short.
  String _bodyToGo(double kg, double needed) {
    final left = shownWeightChange(kg, needed, unit);
    return left <= 0 ? '' : '${numberText(left)} ${unit.name} to go';
  }

  /// In kg the milestones are tonnes. In lb they are the same weights, written
  /// in pounds like the card "Weight lifted" of Insights, short on the medal.
  Award _lifted(Milestone m, int step) {
    final pounds = unit == WeightUnit.lb;
    final target = pounds
        ? weightIn(m.target.toDouble(), unit).round()
        : m.target ~/ 1000;
    final amount = '${numberText(target)} ${pounds ? 'lb' : 'tonnes'}';
    final short = pounds ? '${(target / 1000).round()}k' : '$target';
    final words = pounds ? 'lb' : 'tonnes';
    final reached = m.reachedOn;
    if (reached == null) {
      return Award(
        kind: AwardKind.lifted,
        title: amount,
        value: short,
        unit: words,
        caption: '${numberText(_current(m.current))} of ${numberText(target)}',
        progress: m.current / m.target,
        toGo: _liftedToGo(m, target),
      );
    }
    final day = dayText(reached, today);
    return Award(
      kind: AwardKind.lifted,
      title: amount,
      value: short,
      unit: words,
      caption: _date(reached),
      look: MedalLook.lifted(short, step: step),
      day: reached,
      line: day,
      about: 'Lifted ${_since(first!)}',
      big: day,
    );
  }

  /// Rounded down, so that it never reads as reached.
  num _current(int kg) {
    if (unit == WeightUnit.lb) return weightIn(kg.toDouble(), unit).floor();
    final tonnes = kg / 1000;
    return tonnes < 10 ? (tonnes * 10).floor() / 10 : tonnes.floor();
  }

  /// From the number shown as reached so far, so that the two add up.
  String _liftedToGo(Milestone m, int target) {
    final left = target - _current(m.current);
    final shown = left < 10 ? (left * 10).round() / 10 : left.ceil();
    return '${numberText(shown)} ${unit == WeightUnit.lb ? 'lb' : 'tonnes'} '
        'to go';
  }

  String _capital(String text) => text[0].toUpperCase() + text.substring(1);
}
