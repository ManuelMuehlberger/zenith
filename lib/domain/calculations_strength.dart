import 'calculations_records.dart';
import 'calendar.dart';
import 'exercise.dart';
import 'history.dart';
import 'insights.dart';
import 'muscle.dart';
import 'plan.dart';

// policy: allow-public-api the contract names both as part of this file.
export 'calculations_records.dart' show achievementReport, workoutSummary;

// Strength, rules ST1 to ST6. Pure functions, no clock and no store.

/// kg × (1 + reps ÷ 30)
double oneRepMax(SetEntry set) => set.kg * (1 + set.reps / 30);

/// Exercises done with weight, all of them or those of one main [muscle].
StrengthReport strengthReport(
  List<PastWorkout> history, {
  required DateTime today,
  required Timeframe frame,
  Muscle? muscle,
}) {
  // In the order in which the exercises were first trained.
  final weighted = [
    for (final sessions in _sessionsByExercise(history, today).values)
      if (sessions.where(_isWeighted).toList() case final list
          when list.isNotEmpty)
        list,
  ];
  final shown = [
    for (final sessions in weighted)
      if (muscle == null || sessions.last.exercise.main == muscle) sessions,
  ];
  final exercises = [
    for (final sessions in shown) _strength(sessions, today, frame),
  ];
  final together = _together([for (final e in exercises) e.points]);
  return StrengthReport(
    muscle: muscle,
    exercises: List.unmodifiable(
      stableSorted<ExerciseStrength>(exercises, _largestGainFirst),
    ),
    together: together,
    gainPercent: exercises.every((e) => e.gainPercent == null)
        ? null
        : _gain(
            _atStart(together, (point) => point.date, today, frame).percent,
            together.last.percent,
          ),
    musclesWithData: Set.unmodifiable({
      for (final sessions in weighted) ?sessions.last.exercise.main,
    }),
  );
}

/// Every workout with one exercise, also without weight. [exercise] describes
/// it as it is now, and is needed when it was never done.
ExerciseReport exerciseReport(
  List<PastWorkout> history,
  String exerciseId, {
  required DateTime today,
  required Timeframe frame,
  ExerciseInfo? exercise,
}) {
  final sessions =
      _sessionsByExercise(history, today, only: exerciseId)[exerciseId] ??
      const <_Session>[];
  final info = exercise ?? sessions.lastOrNull?.exercise;
  if (info == null) {
    throw ArgumentError.value(exerciseId, 'exerciseId', 'never done');
  }
  final weighted = sessions.where(_isWeighted).toList();
  return ExerciseReport(
    exercise: info,
    sessions: List.unmodifiable([
      for (final session in sessions)
        ExerciseSession(
          workout: session.workout,
          sets: List.unmodifiable(session.sets),
          best: session.best,
          oneRepMaxKg: oneRepMax(session.best),
          inFrame:
              daysBetween(session.workout.startedAt, today) < daysBack(frame),
        ),
    ]),
    gainKg: weighted.length < 2
        ? null
        : oneRepMax(weighted.last.best) -
              oneRepMax(
                _atStart(
                  weighted,
                  (session) => session.workout.startedAt,
                  today,
                  frame,
                ).best,
              ),
    bestKg: weighted.isEmpty
        ? null
        : heaviestKg(weighted.expand((session) => session.sets)),
  );
}

/// Whether an exercise is followed by its weight, given for the times that are
/// shown, oldest first, whether it had any: the latest and at least half of
/// them must. Otherwise it is followed by its reps.
// policy: allow-public-api one rule for the exercise and the progress page
bool followsWeight(Iterable<bool> times) {
  final all = times.toList();
  return all.isNotEmpty &&
      all.last &&
      all.where((had) => had).length * 2 >= all.length;
}

/// One exercise in one workout.
typedef _Session = ({
  PastWorkout workout,
  ExerciseInfo exercise,
  List<SetEntry> sets,
  SetEntry best,
});

bool _isWeighted(_Session session) => session.best.kg > 0;

/// Oldest first, up to [today].
Map<String, List<_Session>> _sessionsByExercise(
  List<PastWorkout> history,
  DateTime today, {
  String? only,
}) {
  final sessions = <String, List<_Session>>{};
  for (final workout in oldestFirst(history)) {
    if (daysBetween(workout.startedAt, today) < 0) continue;
    final exercises = {
      for (final done in workout.exercises)
        if (done.sets.isNotEmpty && (only == null || done.exercise.id == only))
          done.exercise.id: done.exercise,
    };
    for (final MapEntry(key: id, value: exercise) in exercises.entries) {
      final sets = setsOf(workout, id);
      sessions.putIfAbsent(id, () => []).add((
        workout: workout,
        exercise: exercise,
        sets: sets,
        best: sets.reduce((a, b) => isBetterSet(b, a) ? b : a),
      ));
    }
  }
  return sessions;
}

/// By one-rep max (ST1), without weight by reps, then by time.
bool isBetterSet(SetEntry a, SetEntry b) {
  final (first, second) = (oneRepMax(a), oneRepMax(b));
  if (first != second) return first > second;
  return a.reps != b.reps ? a.reps > b.reps : a.seconds > b.seconds;
}

/// The last value at or before the start of the timeframe, else the first one
/// (ST2). [values] are oldest first.
T _atStart<T>(
  List<T> values,
  DateTime Function(T value) date,
  DateTime today,
  Timeframe frame,
) => values.lastWhere(
  (value) => daysBetween(date(value), today) >= daysBack(frame),
  orElse: () => values.first,
);

/// Between two gains since the start, so not their difference (ST3).
double _gain(double from, double to) => ((100 + to) / (100 + from) - 1) * 100;

/// [sessions] are weighted and not empty.
ExerciseStrength _strength(
  List<_Session> sessions,
  DateTime today,
  Timeframe frame,
) {
  final first = oneRepMax(sessions.first.best);
  final from = oneRepMax(
    _atStart(sessions, (s) => s.workout.startedAt, today, frame).best,
  );
  final to = oneRepMax(sessions.last.best);
  return ExerciseStrength(
    exercise: sessions.last.exercise,
    points: List.unmodifiable([
      for (final session in sessions)
        StrengthPoint(
          date: session.workout.startedAt,
          percent: (oneRepMax(session.best) / first - 1) * 100,
          sets: session.sets.length,
        ),
    ]),
    fromKg: from,
    toKg: to,
    gainPercent: sessions.length < 2 ? null : (to / from - 1) * 100,
  );
}

/// Exercises done once have no gain and come last. The rounding makes gains
/// equal that only differ in the last digits.
int _largestGainFirst(ExerciseStrength a, ExerciseStrength b) {
  double rank(ExerciseStrength e) =>
      ((e.gainPercent ?? double.negativeInfinity) * 1e6).roundToDouble();
  return rank(b).compareTo(rank(a));
}

/// One point for each day with a workout: the average of all curves, each with
/// its last value and 0 before its first day, so that no new exercise makes the
/// line jump (ST3).
List<StrengthPoint> _together(List<List<StrengthPoint>> curves) {
  final steps = [
    for (final (curve, points) in curves.indexed)
      for (final point in points) (curve: curve, point: point),
  ]..sort((a, b) => a.point.date.compareTo(b.point.date));
  final latest = <int, double>{};
  final together = <StrengthPoint>[];
  var sum = 0.0;
  for (final (index, (:curve, :point)) in steps.indexed) {
    sum += point.percent - (latest[curve] ?? 0);
    latest[curve] = point.percent;
    final next = index + 1 < steps.length ? steps[index + 1].point.date : null;
    if (next != null && daysBetween(point.date, next) == 0) continue;
    final date = point.date;
    together.add(
      StrengthPoint(
        date: DateTime(date.year, date.month, date.day),
        percent: sum / curves.length,
      ),
    );
  }
  return List.unmodifiable(together);
}
