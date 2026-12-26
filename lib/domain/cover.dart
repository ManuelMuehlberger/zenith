enum CoverStyle { mosaic, rings, horizon, bloom, thread, braid }

enum CoverColor { orange, peach, steel, night, white }

/// Muscle families that have their own tile shape.
enum CoverFamily { chest, back, shoulders, arms, core, legs, cardio }

class CoverExercise {
  const CoverExercise({
    required this.family,
    required this.sets,
    required this.firstReps,
  });
  final CoverFamily family;
  final int sets;
  final int firstReps;
}

/// Everything needed to draw a cover. No exercises means the ghost cover.
class CoverSpec {
  const CoverSpec({
    required this.style,
    required this.color,
    this.exercises = const [],
    this.image,
  });
  final CoverStyle style;
  final CoverColor color;
  final List<CoverExercise> exercises;

  /// The name of the own picture that is shown instead of the drawn [style].
  final String? image;
}
