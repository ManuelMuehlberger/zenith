import 'dart:math';

import '../../domain/calculations_strength.dart';
import '../../domain/calendar.dart';
import '../../domain/exercise.dart';
import '../../domain/insights.dart';
import '../../domain/plan.dart';
import '../../domain/profile.dart';
import '../../domain/wording.dart';

/// What an exercise is measured by: its one-rep max, without weight its reps
/// (ST6), for cardio its time. An exercise with the body weight that was done
/// with added weight has two views, [added] and [bodyReps].
enum ExerciseMeasure {
  weight('Estimated one-rep max'),
  reps('Most reps'),
  time('Longest time'),

  /// The added weight, and the max on top of the body.
  added('Max on top of the body weight'),

  /// The reps done, and what they are worth without added weight.
  bodyReps('Max reps without weight');

  const ExerciseMeasure(this.label);
  final String label;

  /// Whether [report] has the switch between weight and reps.
  static bool hasViews(ExerciseReport report) =>
      report.exercise.liftsBody &&
      !report.exercise.weightHelps &&
      report.sessions.any((session) => session.hadWeight);

  /// With [hasViews] by [byWeight], which starts as the latest workout was.
  /// Else by the workouts of at least six months, see [followsWeight].
  static ExerciseMeasure of(
    ExerciseReport report,
    Timeframe frame,
    DateTime today, {
    bool? byWeight,
  }) {
    if (hasViews(report)) {
      return byWeight ?? report.sessions.last.hadWeight ? added : bodyReps;
    }
    final shown = _recent(report.sessions, frame, today);
    if (followsWeight(shown.map((session) => session.hadWeight))) {
      return weight;
    }
    return report.exercise.kind == ExerciseKind.cardio ? time : reps;
  }

  /// The workouts of six months or the longer timeframe, or all of them
  /// without any in it.
  static List<ExerciseSession> _recent(
    List<ExerciseSession> sessions,
    Timeframe frame,
    DateTime today,
  ) {
    final window = max(daysBack(frame), daysBack(Timeframe.months6));
    final recent = [
      for (final session in sessions)
        if (daysBetween(session.workout.startedAt, today) < window) session,
    ];
    return recent.isEmpty ? sessions : recent;
  }

  /// The workouts that have something to show, oldest first.
  List<ExerciseSession> chartable(List<ExerciseSession> sessions) =>
      this == weight
      ? sessions.where((session) => session.oneRepMaxKg > 0).toList()
      : sessions;

  static List<ExerciseSession> _within(
    List<ExerciseSession> sessions,
    Timeframe frame,
    DateTime today,
  ) => [
    for (final session in sessions)
      if (daysBetween(session.workout.startedAt, today) < daysBack(frame))
        session,
  ];

  /// The timeframes without a workout for the chart.
  Set<Timeframe> emptyFrames(List<ExerciseSession> sessions, DateTime today) {
    final all = chartable(sessions);
    return {
      for (final frame in Timeframe.values)
        if (_within(all, frame, today).isEmpty) frame,
    };
  }

  /// [frame], or without a workout in it the next longer one that has one.
  Timeframe frameFor(
    List<ExerciseSession> sessions,
    Timeframe frame,
    DateTime today,
  ) {
    final empty = emptyFrames(sessions, today);
    return Timeframe.values
        .skip(frame.index)
        .firstWhere(
          (longer) => !empty.contains(longer),
          orElse: () => Timeframe.all,
        );
  }

  /// The workouts in the chart, those of [frameFor].
  List<ExerciseSession> charted(
    List<ExerciseSession> sessions,
    Timeframe frame,
    DateTime today,
  ) => _within(chartable(sessions), frameFor(sessions, frame, today), today);

  static int _mostReps(ExerciseSession session) =>
      session.sets.map((set) => set.reps).reduce(max);

  static double _heaviest(ExerciseSession session) =>
      session.sets.map((set) => set.kg).reduce(max);

  /// Whether the body weight is known, so that a max can be worked out.
  static bool knowsBody(ExerciseSession session) => session.bodyKg > 0;

  /// Whether the number of [session] is a max and says so.
  bool isMax(ExerciseSession session) => switch (this) {
    weight => true,
    added || bodyReps => knowsBody(session),
    reps || time => false,
  };

  /// The number of one workout. For [added] the max on top of the body, for
  /// [bodyReps] the reps it is worth without added weight, [oneRepMax] turned
  /// round, and never less than were done. Without a body weight the heaviest
  /// added weight and the most reps.
  double valueOf(ExerciseSession session) => switch (this) {
    weight => session.oneRepMaxKg,
    added =>
      knowsBody(session)
          ? max(0, session.oneRepMaxKg - session.bodyKg)
          : _heaviest(session),
    reps => _mostReps(session).toDouble(),
    bodyReps => max(
      _mostReps(session).toDouble(),
      knowsBody(session) ? 30 * (session.oneRepMaxKg / session.bodyKg - 1) : 0,
    ),
    time =>
      session.sets.fold<int>(0, (sum, set) => sum + set.seconds).toDouble(),
  };

  /// The height of the line above the stairs, on the same scale, where there is
  /// one.
  double? lineOf(ExerciseSession session) =>
      isMax(session) ? valueOf(session) : null;

  /// The big number. [isMax] is that of its workout.
  String text(
    double value,
    WeightUnit unit, {
    bool isMax = true,
  }) => switch (this) {
    weight => wholeWeightText(value, unit),
    added when isMax =>
      '${loadText(shownEstimate(value, unit).toDouble(), Equipment.bodyweight)} '
          '${unit.name}',
    added => weightText(value, unit, equipment: Equipment.bodyweight),
    reps || bodyReps => countText(value.round(), 'rep'),
    time => clockText(Duration(seconds: value.round())),
  };

  /// What the number is, read by a screen reader and shown below it where it
  /// does not say so itself.
  String? note(ExerciseSession session, WeightUnit unit, {bool body = false}) =>
      switch (this) {
        weight => body ? 'with body weight' : null,
        added when knowsBody(session) =>
          'on top of your ${wholeWeightText(session.bodyKg, unit)}',
        added => 'Heaviest added weight',
        bodyReps when knowsBody(session) => 'without weight, worked out',
        reps || bodyReps => ExerciseMeasure.reps.label,
        time => label,
      };

  /// How the number changed in [frame] up to the latest workout, from the last
  /// one before it or else the first one (ST2). Null without two to compare.
  String? gain(
    List<ExerciseSession> sessions,
    Timeframe frame,
    DateTime today,
    WeightUnit unit,
  ) {
    final compared = switch (this) {
      weight => chartable(sessions),
      // Without the body weight only times with added weight compare.
      added => [
        for (final session in sessions)
          if (knowsBody(session) || session.hadWeight) session,
      ],
      bodyReps => sessions.where(knowsBody).toList(),
      reps || time => const <ExerciseSession>[],
    };
    if (compared.length < 2) return null;
    final from = compared.lastWhere(
      (s) => daysBetween(s.workout.startedAt, today) >= daysBack(frame),
      orElse: () => compared.first,
    );
    final change = _changeText(from, compared.last, unit);
    final since = compared.first.workout.startedAt;
    return '$change ${changeSpanText(frame, since, today)}';
  }

  /// The difference of the two numbers as they are written.
  String _changeText(
    ExerciseSession from,
    ExerciseSession to,
    WeightUnit unit,
  ) {
    final (a, b) = (valueOf(from), valueOf(to));
    return switch (this) {
      added when !knowsBody(to) => shownChangeText(
        shownWeightChange(a, b, unit),
        unit,
      ),
      bodyReps => repsChangeText(b.round() - a.round()),
      _ => estimateChangeText(a, b, unit),
    };
  }

  /// The height of the stairs: the heaviest weight in kg, the most reps in one
  /// set or the whole time.
  double stepOf(ExerciseSession session) => switch (this) {
    weight || added => setOf(session).kg,
    reps || bodyReps => _mostReps(session).toDouble(),
    time => valueOf(session),
  };

  /// The set under the chart. With weight it is the heaviest one, with the most
  /// reps among equals, also beside the reps of an exercise with two views.
  SetEntry setOf(ExerciseSession session) => switch (this) {
    time => session.best,
    weight || added || bodyReps => session.sets.reduce(
      (a, b) => b.kg > a.kg || (b.kg == a.kg && b.reps > a.reps) ? b : a,
    ),
    reps => session.sets.reduce(
      (a, b) => b.reps > a.reps || (b.reps == a.reps && b.kg > a.kg) ? b : a,
    ),
  };

  /// What the set under the chart is called.
  String get setLabel =>
      this == reps || this == time ? 'Best set' : 'Heaviest set';

  /// A number on a step, with [unit] spelled out on the chosen one.
  String stepText(
    double value,
    WeightUnit unit, {
    bool withUnit = false,
    Equipment? equipment,
  }) {
    final text = switch (this) {
      weight => loadText(shownWeight(value, unit), equipment),
      added => loadText(shownWeight(value, unit), Equipment.bodyweight),
      reps || bodyReps => numberText(value),
      time => clockText(Duration(seconds: value.round())),
    };
    if (!withUnit) return text;
    return switch (this) {
      weight || added => '$text ${unit.name}',
      reps || bodyReps => countText(value, 'rep'),
      time => text,
    };
  }

  /// The workout the big number stands for: the latest one of a max, or the
  /// best count or time. Where some had weight and it is followed by its reps,
  /// the latest one.
  int current(List<ExerciseSession> sessions) {
    if (this == weight) {
      return sessions.lastIndexWhere((session) => session.oneRepMaxKg > 0);
    }
    final latest = sessions.length - 1;
    if (this == added) {
      // Without a body weight a time without added weight says nothing.
      final weighted = sessions.lastIndexWhere(
        (session) => knowsBody(session) || session.hadWeight,
      );
      return weighted < 0 ? latest : weighted;
    }
    if (this == bodyReps && knowsBody(sessions.last)) return latest;
    if (this != time && sessions.any((session) => session.hadWeight)) {
      return latest;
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
String topWeightText(
  List<SetEntry> sets,
  WeightUnit unit, {
  Equipment? equipment,
}) {
  final top = sets.map((set) => set.kg).fold<double>(0, max);
  return top > 0 ? weightText(top, unit, equipment: equipment) : '';
}
