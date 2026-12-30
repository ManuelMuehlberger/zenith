/// What there is to train with in a gym. There is one gym for now.
// policy: allow-public-api the stored settings of a gym.
class Gym {
  Gym({
    this.id = onlyId,
    List<double> platesOffKg = const [15],
    List<double> platesOffLb = const [],
    List<double> dumbbellsKg = const [],
    List<double> dumbbellsLb = const [],
  }) : platesOffKg = List.unmodifiable(platesOffKg),
       platesOffLb = List.unmodifiable(platesOffLb),
       dumbbellsKg = List.unmodifiable(dumbbellsKg),
       dumbbellsLb = List.unmodifiable(dumbbellsLb);

  /// The id of the one gym, the same on every phone.
  static const onlyId = 'main';

  final String id;

  /// The plate sizes that are switched off.
  final List<double> platesOffKg;
  final List<double> platesOffLb;

  /// The dumbbells of the gym, empty for the usual ones.
  final List<double> dumbbellsKg;
  final List<double> dumbbellsLb;

  Map<String, Object?> toMap() => {
    'id': id,
    'platesOffKg': platesOffKg.join(','),
    'platesOffLb': platesOffLb.join(','),
    'dumbbellsKg': dumbbellsKg.join(','),
    'dumbbellsLb': dumbbellsLb.join(','),
  };

  factory Gym.fromMap(Map<String, Object?> map) => Gym(
    id: map['id']! as String,
    platesOffKg: _sizes(map['platesOffKg']),
    platesOffLb: _sizes(map['platesOffLb']),
    dumbbellsKg: _sizes(map['dumbbellsKg']),
    dumbbellsLb: _sizes(map['dumbbellsLb']),
  );

  /// Numbers separated by commas.
  static List<double> _sizes(Object? value) => [
    for (final part in (value as String? ?? '').split(','))
      ?double.tryParse(part),
  ];
}
