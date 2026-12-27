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
  double get totalKg => exercises
      .expand((e) => countedSets(e.sets))
      .fold(0, (sum, set) => sum + set.reps * set.kg);
}
