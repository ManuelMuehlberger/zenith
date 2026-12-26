/// How the weight of an exercise in a plan goes on from one workout to the
/// next. The names are stored.
// policy: allow-public-api named wherever a plan says its weight.
enum WeightWay {
  /// The weight that was lifted last.
  last('Last time'),

  /// A step heavier once every set reached the upper number of reps.
  climbs('Climbs'),

  /// The weight that is set in the plan.
  fixed('Fixed');

  const WeightWay(this.label);
  final String label;

  /// What is stored, [last] for nothing and for a name not known.
  static WeightWay read(Object? name) => values.asNameMap()[name] ?? last;
}

/// How many reps the upper number of a range is above the planned ones when an
/// exercise starts to climb.
const climbRange = 4;
