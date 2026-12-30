import 'cover.dart';
import 'exercise.dart';
import 'plan.dart';

class PastExercise {
  const PastExercise({
    required this.id,
    required this.exercise,
    required this.sets,
    this.restSeconds,
    this.plannedSets,
  });
  final String id;
  final ExerciseInfo exercise;

  /// Logged sets only, of every kind.
  final List<SetEntry> sets;

  /// The rest it had, if known.
  final int? restSeconds;

  /// How many normal sets it had, logged or not, if known. A workout that is
  /// finished now keeps the logged ones only.
  final int? plannedSets;

  /// The kg each set that counts lifted. The help of an assisted machine is not
  /// lifted weight.
  Iterable<double> get liftedBySet => countedSets(
    sets,
  ).map((set) => exercise.weightHelps ? 0 : set.reps * set.kg);

  double get totalKg => liftedBySet.fold(0, (sum, kg) => sum + kg);
}

class PastWorkout {
  const PastWorkout({
    required this.id,
    required this.name,
    required this.style,
    required this.color,
    required this.startedAt,
    required this.minutes,
    required this.exercises,
    this.planId,
    this.mood,
    this.note = '',
    this.coverImage,
  });
  final String id;
  final String? planId;
  final String name;
  final CoverStyle style;
  final CoverColor color;
  final String? coverImage;
  final DateTime startedAt;
  final int minutes;
  final List<PastExercise> exercises;
  final int? mood;
  final String note;

  /// Without warm-ups, like [totalKg].
  int get setCount =>
      exercises.fold(0, (sum, e) => sum + countedSets(e.sets).length);
  double get totalKg => exercises.fold(0, (sum, e) => sum + e.totalKg);
}
