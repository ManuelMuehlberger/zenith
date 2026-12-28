import 'dart:math' as math;

import '../../domain/calendar.dart';
import '../../domain/cover.dart';
import '../../domain/cover_spec.dart';
import '../../domain/exercise.dart';
import '../../domain/history.dart';
import '../../domain/insights.dart';
import '../../domain/plan.dart';
import '../../domain/profile.dart';
import '../../domain/session.dart';
import '../../domain/stores.dart';
import '../../domain/wording.dart';
import '../../ui/card_art/next_set.dart';
import 'home_words.dart';

/// How many exercises a card lists.
const _listed = 3;

/// From this many days without a workout on, the first card starts again.
const _breakDays = 10;

/// One exercise on a card: its name and how much of it.
typedef CardRow = ({String name, String amount});

/// What the button of a card does. A tap elsewhere on it opens the plan, or the
/// same as the button.
enum DeckAction {
  start('Start workout'),
  resume('Continue workout'),
  past('See workout'),
  week('See the week');

  const DeckAction(this.label);
  final String label;
}

/// What the first card of the deck shows in place of the whole cover. The cover
/// is always the one the workout has.
sealed class DeckMoment {
  const DeckMoment();
}

/// The next set of the running workout seen close. While [rest] runs, the cover
/// sinks into the sea.
class NextSetMoment extends DeckMoment {
  const NextSetMoment(this.next, {this.rest});
  final NextSet next;
  final RestTimer? rest;
}

/// The workout of today is done.
class DoneMoment extends DeckMoment {
  const DoneMoment();
}

/// The first workout after a break: the cover rises from the sea.
class ReturnMoment extends DeckMoment {
  const ReturnMoment();
}

/// The covers of this week, oldest first. With [open] the one of the card still
/// misses at their end.
class WeekMoment extends DeckMoment {
  const WeekMoment(this.covers, {this.open = false});
  final List<CoverSpec> covers;
  final bool open;
}

/// A card of the deck: a suggestion, the workout that is running, or what was
/// done today.
class DeckWorkout {
  const DeckWorkout({
    required this.name,
    required this.cover,
    this.action = DeckAction.start,
    this.plan,
    this.pastId,
    this.note,
    this.rows = const [],
    this.footer,
    this.moment,
  });
  final String name;
  final CoverSpec cover;
  final DeckAction action;

  /// Set for a suggestion.
  final WorkoutPlan? plan;

  /// Set for a workout that is done.
  final String? pastId;

  /// The line below the name.
  final String? note;

  /// The first exercises, of a running workout the next unfinished ones.
  final List<CardRow> rows;

  /// `and 1 more, about 50 min`
  final String? footer;
  final DeckMoment? moment;

  /// The same as long as the card stands for the same thing, whatever its
  /// cover and its next set are.
  Object get identity => (action, plan?.id ?? pastId);
}

/// The cards on top of Home: what runs or was done today, then the suggestions.
List<DeckWorkout> readDeck(AppStores stores, DateTime today) {
  final running = stores.session.current;
  final first = running != null
      ? _running(stores, running)
      : _done(stores, today);
  // What the first card stands for is not suggested once more.
  final taken = running != null
      ? {running.planId}
      : {
          for (final done in stores.history.workouts)
            if (daysBetween(done.startedAt, today) == 0) done.planId,
        };
  final suggestions = [
    for (final suggestion in stores.insights.suggestions())
      if (!taken.contains(suggestion.plan.id)) suggestion,
  ];
  return [
    ?first,
    for (final (index, suggestion) in suggestions.indexed)
      if (running == null && index == 0)
        _firstSuggested(stores, suggestion, today, alone: first == null)
      else
        _suggested(suggestion.plan, _noteOf(suggestion.plan, today)),
  ];
}

String? _noteOf(WorkoutPlan plan, DateTime today) => switch (plan.lastDone) {
  null => null,
  final done => lastTrainedText(done, today),
};

DeckWorkout _suggested(WorkoutPlan plan, String? note, {DeckMoment? moment}) {
  final more = plan.exercises.length - _listed;
  final minutes = plannedMinutes(plan);
  return DeckWorkout(
    name: _name(plan.name),
    cover: plan.cover,
    plan: plan,
    note: note,
    moment: moment,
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

/// Only the first suggestion says why, and only [alone] on top it has a moment.
DeckWorkout _firstSuggested(
  AppStores stores,
  WorkoutSuggestion suggestion,
  DateTime today, {
  required bool alone,
}) {
  final plan = suggestion.plan;
  final rested = suggestion.restedMuscles;
  final usual = plan.lastDone != null && rested.isNotEmpty
      ? restedText(rested)
      : _noteOf(plan, today);
  final last = stores.history.workouts.firstOrNull;
  if (!alone || last == null) return _suggested(plan, usual);
  if (daysBetween(last.startedAt, today) >= _breakDays) {
    final minutes = plannedMinutes(plan);
    return _suggested(
      plan,
      minutes == 0 ? 'Start again' : 'Start again, about $minutes min',
      moment: const ReturnMoment(),
    );
  }
  final goal = _goal(stores);
  final week = _week(stores, today);
  if (goal < 2 || week.length != goal - 1) return _suggested(plan, usual);
  return _suggested(
    plan,
    'One more makes $goal of $goal this week',
    moment: WeekMoment([for (final done in week) done.cover], open: true),
  );
}

int _goal(AppStores stores) => stores.profile.profile?.weeklyGoal ?? 3;

/// The workouts of this week, oldest first.
List<PastWorkout> _week(AppStores stores, DateTime today) => [
  for (final workout in stores.history.workouts)
    if (mondayOf(workout.startedAt) == mondayOf(today) &&
        daysBetween(workout.startedAt, today) >= 0)
      workout,
].reversed.toList();

/// The last workout of today, or the week when that one completed it.
DeckWorkout? _done(AppStores stores, DateTime today) {
  final week = _week(stores, today);
  final last = week.lastOrNull;
  if (last == null || daysBetween(last.startedAt, today) != 0) return null;
  final goal = _goal(stores);
  if (goal > 1 && week.length == goal) {
    return DeckWorkout(
      name: 'Week complete',
      cover: last.cover,
      action: DeckAction.week,
      note: '$goal of $goal workouts',
      moment: WeekMoment([for (final done in week) done.cover]),
    );
  }
  return DeckWorkout(
    name: 'Done for today',
    cover: last.cover,
    action: DeckAction.past,
    pastId: last.id,
    note:
        '${_name(last.name)}, ${countText(last.setCount, 'set')} '
        'in ${hoursText(last.minutes)}',
    moment: const DoneMoment(),
  );
}

DeckWorkout _running(AppStores stores, RunningWorkout workout) {
  final sets = workout.exercises.expand((e) => e.sets);
  final open = [
    for (final e in workout.exercises)
      if (!e.isDone) e,
  ];
  final more = open.length - _listed;
  // The one that is up, unless its sets are all done.
  final up = exerciseUp(
    workout,
    resting: stores.session.rest != null,
    restSetId: stores.session.restSetId,
  );
  final next = open.where((e) => e.id == up).firstOrNull ?? open.firstOrNull;
  return DeckWorkout(
    name: next?.exercise.name ?? _name(workout.name),
    cover: workout.cover,
    action: DeckAction.resume,
    note: next != null
        ? _setText(stores, next)
        : sets.isEmpty
        ? null
        : 'All ${countText(sets.length, 'set')} done',
    rows: [
      for (final e in open.take(_listed))
        (
          name: e.exercise.name,
          amount: partSetsText(_logged(e), e.sets.length),
        ),
    ],
    footer: more > 0 ? 'and $more more' : null,
    moment: next == null
        ? null
        : NextSetMoment(_pictureOf(next), rest: stores.session.rest),
  );
}

int _logged(SessionExercise exercise) =>
    exercise.sets.where((set) => set.logged != null).length;

/// The sets of [exercise] as its cover has them: a warm-up is no piece of it
/// (ST11), so while one is up it is the first piece that comes.
NextSet _pictureOf(SessionExercise exercise) {
  final counted = exercise.sets.where((set) => set.kind.isCounted);
  final sets = math.max(1, counted.length);
  final logged = counted.where((set) => set.logged != null).length;
  return NextSet(
    family: coverFamilyOf(exercise.exercise),
    done: math.min(logged, sets - 1),
    sets: sets,
  );
}

/// `Set 2 of 3, 50 kg × 8` or `Warm-up, 20 kg × 10`, of a single normal set
/// only what it is.
String _setText(AppStores stores, SessionExercise exercise) {
  final up = exercise.sets.indexWhere((set) => set.logged == null);
  final set = exercise.sets[up];
  final unit = stores.profile.profile?.unit ?? WeightUnit.kg;
  final info = exercise.exercise;
  final entry =
      stores.session.draftOf(set) ??
      (info.kind == ExerciseKind.cardio
          ? set.planned
          : strengthStart(info, set, unit));
  final amount = setText(entry, unit, planned: true, equipment: info.equipment);
  if (exercise.sets.length == 1 && set.kind == SetKind.normal) return amount;
  final place = setPlace(exercise.kinds, up);
  return entry.reps == 0 && entry.seconds == 0 ? place : '$place, $amount';
}

String _name(String name) => name.isEmpty ? 'Workout' : name;
