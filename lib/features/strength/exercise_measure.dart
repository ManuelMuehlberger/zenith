import 'dart:math';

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

  /// Bars stay wide enough to be seen and picked: the newest [_single]
  /// workouts have one each.
  static const _single = 24;

  /// All older workouts share this many bars.
  static const _groups = 12;

  /// The workouts that get a bar, oldest first. After years the older ones are
  /// in groups of about equal size, and a group shows its best workout. So
  /// every bar is still one workout with its date and set.
  List<ExerciseSession> bars(List<ExerciseSession> sessions) {
    final older = sessions.length - _single;
    if (older <= _groups) return sessions;
    return [
      for (var group = 0; group < _groups; group++)
        sessions
            .sublist(older * group ~/ _groups, older * (group + 1) ~/ _groups)
            .reduce((best, s) => valueOf(s) >= valueOf(best) ? s : best),
      ...sessions.sublist(older),
    ];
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
