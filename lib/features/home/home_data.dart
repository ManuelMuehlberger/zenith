import 'package:material_ui/material_ui.dart';

import '../../domain/calendar.dart';
import '../../domain/cover.dart';
import '../../domain/cover_spec.dart';
import '../../domain/history.dart';
import '../../domain/insights.dart';
import '../../domain/muscle.dart';
import '../../domain/plan.dart';
import '../../domain/profile.dart';
import '../../domain/session.dart';
import '../../domain/stores.dart';
import '../../domain/volume_focus.dart';
import '../../domain/wording.dart';
import '../../ui/awards.dart';
import '../../ui/medals.dart';
import 'home_words.dart';

/// A new best or medal older than this gives way to the latest milestone.
const _newDays = 30;

/// Within this many days a new medal stays, however close the next one is.
const _freshDays = 1;

/// What counts as close to the next medal.
const _closeShare = 0.9;
const _closeWorkouts = 3;
const _closeKg = 2.5;
const _usualWorkouts = 8;

/// How long the day of every 50th workout stays gold.
const _goldDays = 7;

/// How many exercises a card lists.
const _listed = 3;

/// One exercise on a card: its name and how much of it.
typedef CardRow = ({String name, String amount});

/// A workout of the deck: a suggestion, or the one that is running.
class DeckWorkout {
  const DeckWorkout({
    required this.name,
    required this.cover,
    this.plan,
    this.running = false,
    this.note,
    this.rows = const [],
    this.footer,
  });
  final String name;
  final CoverSpec cover;

  /// Null for a running workout.
  final WorkoutPlan? plan;
  final bool running;

  /// The line below the name.
  final String? note;

  /// The first exercises, of a running workout the next unfinished ones.
  final List<CardRow> rows;

  /// `and 1 more, about 50 min`
  final String? footer;
}

/// The medal tile: a new best or medal, or the next one when it is close.
class HomeAward {
  const HomeAward({
    required this.heading,
    required this.title,
    required this.subtitle,
    this.look,
    this.open,
  });

  /// `New best`, `New medal`, `Next medal`.
  final String heading;
  final String title;
  final String subtitle;

  /// Of a reached medal.
  final MedalLook? look;

  /// The medal still to come, drawn as a ring.
  final Award? open;

  /// What the whole tile says to screen readers.
  String get label {
    final name = open == null ? '' : ' ${open!.title},';
    return '$heading,$name $title, $subtitle. Open achievements';
  }
}

/// The day of every 50th workout while it is gold.
class GoldDay {
  const GoldDay({required this.day, required this.number, this.look});
  final DateTime day;
  final int number;

  /// Its medal. Not every 50 has one.
  final MedalLook? look;

  /// `50 workouts`
  String get title => countText(number, 'workout');
}

/// The sets of the last 7 days.
class HomeVolume {
  const HomeVolume({
    required this.sets,
    required this.byMuscle,
    this.focus = wholeBody,
  });
  final double sets;
  final Map<Muscle, double> byMuscle;

  /// How close the tile looks, and at what.
  final VolumeFocus focus;

  bool get _isWhole => focus.view == VolumeView.whole;
  bool get _isLegs =>
      focus.view == VolumeView.legs || focus.view == VolumeView.legsBack;

  /// `39 sets`, in a close view those of the part shown.
  String get title => countText(_isWhole ? sets : focus.partSets, 'set');

  /// `last 7 days`, `upper body, 7 days`
  String get subtitle =>
      _isWhole ? 'last 7 days' : '${_isLegs ? 'legs' : 'upper body'}, 7 days';

  /// What the whole tile says to screen readers.
  String get label {
    final part = _isWhole ? '' : ' for ${_isLegs ? 'legs' : 'the upper body'}';
    return 'Volume, $title$part in the last 7 days';
  }

  /// `Chest 7 sets, Back 11 sets` (FG4).
  String get muscleText => [
    for (final muscle in Muscle.values)
      if ((byMuscle[muscle] ?? 0) > 0)
        '${muscle.label} ${countText(byMuscle[muscle]!, 'set')}',
  ].join(', ');
}

/// Everything Home shows, read once after the stores changed.
class HomeData {
  HomeData._({
    required this.today,
    required this.firstName,
    required this.weekText,
    required this.figure,
    required this.hasPlans,
    required this.deck,
    required this.history,
    this.volume,
    this.award,
    this.year,
    this.goldDay,
  });

  factory HomeData.read(AppStores stores) {
    final now = stores.now();
    final today = DateTime(now.year, now.month, now.day);
    final profile = stores.profile.profile;
    final unit = profile?.unit ?? WeightUnit.kg;
    final history = stores.history.workouts;
    final running = stores.session.current;
    final insights = stores.insights;
    final goal = countText(profile?.weeklyGoal ?? 3, 'workout');
    final moments = insights.goldMoments();
    final year = _year(moments, today);
    return HomeData._(
      today: today,
      firstName: (profile?.name ?? '').trim().split(RegExp(r'\s+')).first,
      weekText: year == null
          ? '${insights.doneThisWeek} of $goal this week'
          : _yearText(year, history.length),
      year: year,
      // At most one gold thing on a screen, and the year comes first.
      goldDay: year == null ? _goldDay(stores, moments, today) : null,
      figure: profile?.figure ?? FigureShape.female,
      hasPlans: stores.plans.plans.isNotEmpty,
      deck: _deck(running, insights.suggestions(), today),
      history: history,
      volume: history.isEmpty
          ? null
          : _volume(insights, volumeFocus(history, today)),
      award: history.isEmpty ? null : _award(stores, today, unit),
    );
  }

  final DateTime today;
  final String firstName;
  final String weekText;
  final FigureShape figure;
  final bool hasPlans;
  final List<DeckWorkout> deck;

  /// Newest first.
  final List<PastWorkout> history;
  final HomeVolume? volume;
  final HomeAward? award;

  /// Set on the day a full year since the first workout is over.
  final int? year;
  final GoldDay? goldDay;

  String get greeting => firstName.isEmpty ? 'Hey' : 'Hey, $firstName';
  String get initial =>
      firstName.isEmpty ? '' : firstName.characters.first.toUpperCase();

  /// Until there is something older than this month, one month is enough.
  bool get hasOlderMonths =>
      history.isNotEmpty &&
      history.last.startedAt.isBefore(DateTime(today.year, today.month));
}

int? _year(List<GoldMoment> moments, DateTime today) => moments
    .where((m) => m.kind == GoldKind.years && daysBetween(m.day, today) == 0)
    .firstOrNull
    ?.number;

String _yearText(int year, int workouts) {
  final years = year == 1 ? 'One year' : '$year years';
  return '$years today, ${countText(workouts, 'workout')}';
}

/// The newest 50th workout, for a week. A day that was also a full year stays
/// as all others.
GoldDay? _goldDay(AppStores stores, List<GoldMoment> moments, DateTime today) {
  final moment = moments.where((m) => m.kind == GoldKind.workouts).lastOrNull;
  if (moment == null || daysBetween(moment.day, today) >= _goldDays) {
    return null;
  }
  final isYear = moments.any(
    (m) => m.kind == GoldKind.years && m.day == moment.day,
  );
  if (isYear) return null;
  final medal = AchievementData.read(stores)
      .reached(AwardKind.workouts)
      .where((award) => award.value == '${moment.number}')
      .firstOrNull;
  return GoldDay(day: moment.day, number: moment.number!, look: medal?.look);
}

HomeVolume _volume(InsightsReader insights, VolumeFocus focus) {
  final report = insights.volume(Timeframe.days7);
  return HomeVolume(
    focus: focus,
    sets: report.total.value,
    byMuscle: {
      for (final MapEntry(:key, :value) in report.byMuscle.entries)
        key: value.value,
    },
  );
}

List<DeckWorkout> _deck(
  RunningWorkout? running,
  List<WorkoutSuggestion> suggestions,
  DateTime today,
) {
  final rest = [
    for (final suggestion in suggestions)
      if (running?.planId == null || suggestion.plan.id != running!.planId)
        suggestion,
  ];
  return [
    if (running != null) _running(running),
    for (final (index, suggestion) in rest.indexed)
      _suggested(
        suggestion,
        today,
        // Only the first card of the deck says why.
        first: running == null && index == 0,
      ),
  ];
}

DeckWorkout _suggested(
  WorkoutSuggestion suggestion,
  DateTime today, {
  required bool first,
}) {
  final plan = suggestion.plan;
  final done = plan.lastDone;
  final rested = suggestion.restedMuscles;
  final more = plan.exercises.length - _listed;
  final minutes = plannedMinutes(plan);
  return DeckWorkout(
    name: _name(plan.name),
    cover: plan.cover,
    plan: plan,
    note: done == null
        ? null
        : first && rested.isNotEmpty
        ? restedText(rested)
        : lastTrainedText(done, today),
    rows: [
      for (final planned in plan.exercises.take(_listed))
        (
          name: planned.exercise.name,
          amount: planText(planned.sets, topReps: planned.range),
        ),
    ],
    footer: minutes == 0
        ? null
        : more > 0
        ? 'and $more more, about $minutes min'
        : 'About $minutes min',
  );
}

DeckWorkout _running(RunningWorkout workout) {
  final sets = workout.exercises.expand((e) => e.sets);
  final done = sets.where((set) => set.logged != null).length;
  final open = [
    for (final e in workout.exercises)
      if (e.sets.any((set) => set.logged == null)) e,
  ];
  final more = open.length - _listed;
  return DeckWorkout(
    name: _name(workout.name),
    cover: workout.cover,
    running: true,
    note: sets.isEmpty
        ? null
        : '$done of ${countText(sets.length, 'set')} done',
    rows: [
      for (final e in open.take(_listed))
        (
          name: e.exercise.name,
          amount: partSetsText(
            e.sets.where((set) => set.logged != null).length,
            e.sets.length,
          ),
        ),
    ],
    footer: more > 0 ? 'and $more more' : null,
  );
}

String _name(String name) => name.isEmpty ? 'Workout' : name;

HomeAward? _award(AppStores stores, DateTime today, WeightUnit unit) {
  final data = AchievementData.read(stores);
  final newest = data.newest;
  final age = newest == null ? null : daysBetween(newest.day!, today);
  if (age == null || age > _freshDays) {
    final close = _close(stores, data, unit);
    if (close != null) return close;
  }
  if (newest != null && age! <= _newDays) return _new(newest, today);
  // Nothing new: the latest milestone, however old.
  Award? latest;
  for (final kind in AwardKind.values) {
    final award = data.reached(kind).firstOrNull;
    if (kind == AwardKind.record || award == null) continue;
    if (latest == null || daysBetween(latest.day!, award.day!) > 0) {
      latest = award;
    }
  }
  return latest == null ? null : _new(latest, today, heading: 'Latest medal');
}

HomeAward _new(Award award, DateTime today, {String heading = 'New medal'}) {
  final about = award.about;
  final (title, subtitle) = switch (award.kind) {
    AwardKind.record || AwardKind.bodyWeight => (award.title, award.line),
    AwardKind.weeks => ('${award.value} weeks', 'in a row'),
    AwardKind.lifted => (award.title, midSentence(about)),
    // The first workout has nothing to count from.
    AwardKind.workouts => (
      award.title,
      about.isEmpty ? dayText(award.day!, today) : midSentence(about),
    ),
  };
  return HomeAward(
    heading: award.kind == AwardKind.record ? 'New best' : heading,
    title: title,
    subtitle: subtitle,
    look: award.look,
  );
}

/// The next medal with the most progress among those that are close.
HomeAward? _close(AppStores stores, AchievementData data, WeightUnit unit) {
  final report = stores.insights.achievements();
  final close = [
    ?_closeCount(report.workouts.last, data.next(AwardKind.workouts)!),
    ?_closeWeek(stores, report.weeksInARow.last, data.next(AwardKind.weeks)!),
    ?_closeBodyWeight(
      report.timesBodyWeight.last,
      data.next(AwardKind.bodyWeight)!,
      unit,
    ),
    ?_closeLifted(stores, report, data.next(AwardKind.lifted)!, unit),
  ];
  if (close.isEmpty) return null;
  return close.reduce((a, b) => b.open!.progress > a.open!.progress ? b : a);
}

HomeAward _next(Award open, String title, String subtitle) => HomeAward(
  heading: 'Next medal',
  title: title,
  subtitle: subtitle,
  open: open,
);

HomeAward? _closeCount(Milestone next, Award open) {
  final left = next.target - next.current;
  if (left > _closeWorkouts || next.current < next.target * _closeShare) {
    return null;
  }
  return _next(open, '$left to go', countText(next.current, 'workout'));
}

/// Close when only this week is missing.
HomeAward? _closeWeek(AppStores stores, Milestone next, Award open) {
  final goal = stores.profile.profile?.weeklyGoal ?? 3;
  if (next.target - next.current != 1 || stores.insights.doneThisWeek >= goal) {
    return null;
  }
  return _next(open, '1 to go', '${countText(next.current, 'week')} in a row');
}

HomeAward? _closeBodyWeight(
  BodyWeightMilestone next,
  Award open,
  WeightUnit unit,
) {
  final needed = next.neededKg;
  final kg = next.kg;
  if (needed == null || kg == null || needed - kg > _closeKg) return null;
  final left = shownWeightChange(kg, needed, unit);
  // It reads as reached, though it is a few grams short.
  if (left <= 0) return null;
  return _next(
    open,
    '${numberText(left)} ${unit.name} to go',
    next.exercise!.name,
  );
}

/// Close when a usual workout, the median of the last ones, reaches it.
HomeAward? _closeLifted(
  AppStores stores,
  AchievementReport report,
  Award open,
  WeightUnit unit,
) {
  final next = report.weightLifted.last;
  final last = [
    for (final workout in stores.history.workouts.take(_usualWorkouts))
      workout.totalKg,
  ]..sort();
  if (last.isEmpty) return null;
  final middle = last.length ~/ 2;
  final median = last.length.isOdd
      ? last[middle]
      : (last[middle - 1] + last[middle]) / 2;
  if (median < next.target - next.current) return null;
  // Rounded down, so that it never reads as reached.
  final done = unit == WeightUnit.lb
      ? '${numberText(weightIn(next.current.toDouble(), unit).floor())} lb'
      : '${numberText(next.current ~/ 1000)} tonnes';
  return _next(open, '1 workout to go', done);
}
