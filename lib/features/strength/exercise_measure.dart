import 'dart:math';

import '../../domain/calendar.dart';
import '../../domain/exercise.dart';
import '../../domain/insights.dart';
import '../../domain/plan.dart';
import '../../domain/profile.dart';
import '../../domain/wording.dart';
import 'strength_texts.dart';

/// What an exercise is measured by: its one-rep max, without weight its reps
/// (ST6), for cardio its time.
enum ExerciseMeasure {
  weight('Estimated one-rep max'),
  reps('Most reps'),
  time('Longest time');

  const ExerciseMeasure(this.label);
  final String label;

  static ExerciseMeasure of(ExerciseReport report) {
    if (report.bestKg != null) return weight;
    return report.exercise.kind == ExerciseKind.cardio ? time : reps;
  }

  /// The number of one workout, as the bars show it.
  double valueOf(ExerciseSession session) => switch (this) {
    weight => session.oneRepMaxKg,
    reps => session.sets.map((set) => set.reps).reduce(max).toDouble(),
    time =>
      session.sets.fold<int>(0, (sum, set) => sum + set.seconds).toDouble(),
  };

  String text(double value, WeightUnit unit) => switch (this) {
    weight => wholeWeightText(value, unit),
    reps => countText(value, 'rep'),
    time => clockText(Duration(seconds: value.round())),
  };

  /// The chart shows six months, and more only when the timeframe is longer.
  static int _window(Timeframe frame) =>
      max(daysBack(frame), daysBack(Timeframe.months6));

  /// The workouts in the chart, oldest first. An exercise that was not done in
  /// that time shows all of them, so that the chart is never empty (GR6).
  List<ExerciseSession> charted(
    List<ExerciseSession> sessions,
    Timeframe frame,
    DateTime today,
  ) {
    final counted = this == weight
        ? sessions.where((session) => session.oneRepMaxKg > 0).toList()
        : sessions;
    final recent = [
      for (final session in counted)
        if (daysBetween(session.workout.startedAt, today) < _window(frame))
          session,
    ];
    return recent.isEmpty ? counted : recent;
  }

  /// The height of the stairs: the heaviest weight in kg, the most reps in one
  /// set or the whole time.
  double stepOf(ExerciseSession session) => switch (this) {
    weight => setOf(session).kg,
    reps || time => valueOf(session),
  };

  /// The set under the chart. With weight it is the heaviest one, with the most
  /// reps among equals.
  SetEntry setOf(ExerciseSession session) {
    if (this != weight) return session.best;
    return session.sets.reduce(
      (a, b) => b.kg > a.kg || (b.kg == a.kg && b.reps > a.reps) ? b : a,
    );
  }

  /// What the set under the chart is called.
  String get setLabel => this == weight ? 'Heaviest set' : 'Best set';

  /// A number on a step, with [unit] spelled out on the chosen one.
  String stepText(double value, WeightUnit unit, {bool withUnit = false}) {
    final text = switch (this) {
      weight => numberText(shownWeight(value, unit)),
      reps => numberText(value),
      time => clockText(Duration(seconds: value.round())),
    };
    if (!withUnit) return text;
    return switch (this) {
      weight => '$text ${unit.name}',
      reps => countText(value, 'rep'),
      time => text,
    };
  }

  /// The workout the big number stands for: the latest estimate, or the best
  /// count or time.
  int current(List<ExerciseSession> sessions) {
    if (this == weight) {
      return sessions.lastIndexWhere((session) => session.oneRepMaxKg > 0);
    }
    var best = 0;
    for (final (index, session) in sessions.indexed) {
      if (valueOf(session) >= valueOf(sessions[best])) best = index;
    }
    return best;
  }
}

/// `4 × 8`, without the weight, which has a column of its own.
String repsOnlyText(List<SetEntry> sets, WeightUnit unit) => setsText([
  for (final set in sets)
    set.seconds > 0 ? set : SetEntry.strength(reps: set.reps, kg: 0),
], unit);

/// The heaviest weight of a workout, empty without any.
String topWeightText(List<SetEntry> sets, WeightUnit unit) {
  final top = sets.map((set) => set.kg).fold<double>(0, max);
  return top > 0 ? weightText(top, unit) : '';
}
