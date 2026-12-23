import 'package:material_ui/material_ui.dart';

import '../../domain/calendar.dart';
import '../../domain/cover.dart';
import '../../domain/cover_spec.dart';
import '../../domain/exercise.dart';
import '../../domain/history.dart';
import '../../domain/insights.dart';
import '../../domain/muscle.dart';
import '../../domain/plan.dart';
import '../../domain/profile.dart';
import '../../domain/session.dart';
import '../../domain/stores.dart';
import '../../domain/wording.dart';
import 'home_words.dart';

/// A record older than this gives way to the latest milestone.
const _newBestDays = 30;

/// The loaded bar of a card: the first barbell exercise.
typedef CardBar = ({double kg, String text});

/// A workout of the deck: a suggestion, or the one that is running.
class DeckWorkout {
  const DeckWorkout({
    required this.name,
    required this.cover,
    this.plan,
    this.running = false,
    this.note,
    this.bar,
    this.exercises,
    this.counts,
  });
  final String name;
  final CoverSpec cover;

  /// Null for a running workout.
  final WorkoutPlan? plan;
  final bool running;

  /// The line below the name.
  final String? note;

  /// Without a bar the card lists [exercises] and [counts].
  final CardBar? bar;
  final String? exercises;
  final String? counts;
}

/// The medal tile: a new best, or else the latest milestone.
class HomeAward {
  const HomeAward({
    required this.value,
    required this.unit,
    required this.kind,
    required this.title,
    required this.subtitle,
    required this.label,
    this.first = false,
  });
  final String value;
  final String unit;
  final AwardKind kind;
  final String title;
  final String subtitle;

  /// What the whole tile says to screen readers.
  final String label;

  /// The first workout has a medal of its own.
  final bool first;
}

enum AwardKind { record, weeks, workouts }

/// The sets of the last 7 days.
class HomeVolume {
  const HomeVolume({required this.sets, required this.byMuscle});
  final double sets;
  final Map<Muscle, double> byMuscle;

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
    required this.unit,
    required this.figure,
    required this.hasPlans,
    required this.deck,
    required this.history,
    this.volume,
    this.award,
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
    return HomeData._(
      today: today,
      firstName: (profile?.name ?? '').trim().split(RegExp(r'\s+')).first,
      weekText: '${insights.doneThisWeek} of $goal this week',
      unit: unit,
      figure: profile?.figure ?? FigureShape.female,
      hasPlans: stores.plans.plans.isNotEmpty,
      deck: _deck(running, insights.suggestions(), today, unit),
      history: history,
      volume: history.isEmpty ? null : _volume(insights),
      award: history.isEmpty ? null : _award(insights, today, unit),
    );
  }

  final DateTime today;
  final String firstName;
  final String weekText;
  final WeightUnit unit;
  final FigureShape figure;
  final bool hasPlans;
  final List<DeckWorkout> deck;

  /// Newest first.
  final List<PastWorkout> history;
  final HomeVolume? volume;
  final HomeAward? award;

  String get greeting => firstName.isEmpty ? 'Hey' : 'Hey, $firstName';
  String get initial =>
      firstName.isEmpty ? '' : firstName.characters.first.toUpperCase();

  /// Until there is something older than this month, one month is enough.
  bool get hasOlderMonths =>
      history.isNotEmpty &&
      history.last.startedAt.isBefore(DateTime(today.year, today.month));
}

HomeVolume _volume(InsightsReader insights) {
  final report = insights.volume(Timeframe.days7);
  return HomeVolume(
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
  WeightUnit unit,
) {
  final rest = [
    for (final suggestion in suggestions)
      if (running?.planId == null || suggestion.plan.id != running!.planId)
        suggestion,
  ];
  return [
    if (running != null) _running(running, unit),
    for (final (index, suggestion) in rest.indexed)
      _suggested(
        suggestion,
        today,
        unit,
        // Only the first card of the deck says why.
        first: running == null && index == 0,
      ),
  ];
}

DeckWorkout _suggested(
  WorkoutSuggestion suggestion,
  DateTime today,
  WeightUnit unit, {
  required bool first,
}) {
  final plan = suggestion.plan;
  final done = plan.lastDone;
  final rested = suggestion.restedMuscles;
  return _workout(
    name: plan.name,
    cover: plan.cover,
    plan: plan,
    note: done == null
        ? null
        : first && rested.isNotEmpty
        ? restedText(rested)
        : lastTrainedText(done, today),
    exercises: [
      for (final planned in plan.exercises) (planned.exercise, planned.sets),
    ],
    showBar: done != null,
    unit: unit,
  );
}

DeckWorkout _running(RunningWorkout workout, WeightUnit unit) {
  final sets = workout.exercises.expand((e) => e.sets);
  final done = sets.where((set) => set.logged != null).length;
  return _workout(
    name: workout.name,
    cover: workout.cover,
    running: true,
    note: sets.isEmpty
        ? null
        : '$done of ${countText(sets.length, 'set')} done',
    exercises: [
      for (final e in workout.exercises)
        (e.exercise, [for (final set in e.sets) set.logged ?? set.planned]),
    ],
    showBar: true,
    unit: unit,
  );
}

DeckWorkout _workout({
  required String name,
  required CoverSpec cover,
  required List<(ExerciseInfo, List<SetEntry>)> exercises,
  required bool showBar,
  required WeightUnit unit,
  WorkoutPlan? plan,
  String? note,
  bool running = false,
}) {
  final barbell = showBar
      ? exercises
            .where((e) => e.$1.equipment == Equipment.barbell)
            .where((e) => e.$2.isNotEmpty)
            .firstOrNull
      : null;
  final kg = barbell?.$2.fold(0.0, (top, set) => set.kg > top ? set.kg : top);
  final sets = exercises.fold(0, (sum, e) => sum + e.$2.length);
  return DeckWorkout(
    name: name.isEmpty ? 'Workout' : name,
    cover: cover,
    plan: plan,
    running: running,
    note: note,
    bar: barbell == null
        ? null
        : (
            kg: kg!,
            text: kg == 0
                ? barbell.$1.name
                : '${barbell.$1.name}, ${weightText(kg, unit)}',
          ),
    exercises: barbell != null || exercises.isEmpty
        ? null
        : exerciseListText([for (final e in exercises) e.$1.name]),
    counts: barbell != null || exercises.isEmpty
        ? null
        : '${countText(exercises.length, 'exercise')}, '
              '${countText(sets, 'set')}',
  );
}

HomeAward? _award(InsightsReader insights, DateTime today, WeightUnit unit) {
  final report = insights.achievements();
  final best = report.records.firstOrNull;
  if (best != null && daysBetween(best.date, today) <= _newBestDays) {
    final number = weightText(best.kg, unit, withUnit: false);
    return HomeAward(
      value: number,
      unit: unit.name,
      kind: AwardKind.record,
      title: 'New best',
      subtitle: best.exercise.name,
      label:
          'New best, ${midSentence(best.exercise.name)} $number ${unit.name}. '
          'Open achievements',
    );
  }
  return _milestone(report, today);
}

/// The milestone reached last. Weeks win over workouts of the same day.
HomeAward? _milestone(AchievementReport report, DateTime today) {
  final reached = [
    for (final m in report.weeksInARow) (AwardKind.weeks, m),
    for (final m in report.workouts) (AwardKind.workouts, m),
  ].where((entry) => entry.$2.reachedOn != null);
  if (reached.isEmpty) return null;
  final (kind, milestone) = reached.reduce(
    (a, b) => daysBetween(a.$2.reachedOn!, b.$2.reachedOn!) > 0 ? b : a,
  );
  final target = milestone.target;
  final first = kind == AwardKind.workouts && target == 1;
  final title = first
      ? 'First workout'
      : kind == AwardKind.weeks
      ? '${countText(target, 'week')} in a row'
      : countText(target, 'workout');
  return HomeAward(
    value: '$target',
    unit: kind == AwardKind.weeks ? 'weeks' : 'workouts',
    kind: kind,
    first: first,
    title: title,
    subtitle: dayText(milestone.reachedOn!, today),
    label: '$title. Open achievements',
  );
}
