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

enum FigureShape { female, male }

enum FigureSide { front, back }
