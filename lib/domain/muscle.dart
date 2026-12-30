/// The eleven groups shown to the user, in display order.
enum Muscle {
  chest('Chest'),
  back('Back'),
  shoulders('Shoulders'),
  biceps('Biceps'),
  triceps('Triceps'),
  forearms('Forearms'),
  core('Core'),
  quads('Quads'),
  hamstrings('Hamstrings'),
  glutes('Glutes'),
  calves('Calves');

  const Muscle(this.label);
  final String label;
}

/// The parts of the muscles that are split, in display order. They only say
/// more about an exercise: what is stored and counted are the muscles.
enum MusclePart {
  upperChest(Muscle.chest, 'Upper chest'),
  chest(Muscle.chest, 'Chest'),
  lats(Muscle.back, 'Lats'),
  middleBack(Muscle.back, 'Middle back'),
  lowerBack(Muscle.back, 'Lower back'),
  traps(Muscle.back, 'Traps'),
  frontShoulders(Muscle.shoulders, 'Front shoulders', 'Front'),
  sideShoulders(Muscle.shoulders, 'Side shoulders', 'Side'),
  rearShoulders(Muscle.shoulders, 'Rear shoulders', 'Rear'),
  abs(Muscle.core, 'Abs'),
  obliques(Muscle.core, 'Obliques');

  const MusclePart(this.muscle, this.label, [String? short])
    : short = short ?? label;
  final Muscle muscle;

  /// The name where the muscle is not named beside it.
  final String label;

  /// The name below the muscle, `Front` below `Shoulders`.
  final String short;

  /// The parts of [muscle], none where it is not split.
  static List<MusclePart> of(Muscle muscle) => [
    for (final part in values)
      if (part.muscle == muscle) part,
  ];
}

enum FigureShape { female, male }

enum FigureSide { front, back }
