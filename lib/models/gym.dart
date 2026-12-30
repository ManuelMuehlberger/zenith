import '../domain/profile.dart';

/// What there is to train with in a gym. There is one gym for now.
// policy: allow-public-api the stored settings of a gym.
class Gym {
  Gym({
    this.id = onlyId,
    List<double> platesOffKg = const [15],
    List<double> platesOffLb = const [],
    List<double> dumbbellsKg = const [],
    List<double> dumbbellsLb = const [],
    this.highestLevel = usualHighestLevel,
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

  /// The highest level of the cardio machines.
  final int highestLevel;

  Map<String, Object?> toMap() => {
    'id': id,
    'platesOffKg': platesOffKg.join(','),
    'platesOffLb': platesOffLb.join(','),
    'dumbbellsKg': dumbbellsKg.join(','),
    'dumbbellsLb': dumbbellsLb.join(','),
    'highestLevel': highestLevel,
  };

  factory Gym.fromMap(Map<String, Object?> map) => Gym(
    id: map['id']! as String,
    platesOffKg: _sizes(map['platesOffKg']),
    platesOffLb: _sizes(map['platesOffLb']),
    dumbbellsKg: _sizes(map['dumbbellsKg']),
    dumbbellsLb: _sizes(map['dumbbellsLb']),
    highestLevel: (map['highestLevel'] as int? ?? usualHighestLevel).clamp(
      leastHighestLevel,
      mostHighestLevel,
    ),
  );

  /// Numbers separated by commas.
  static List<double> _sizes(Object? value) => [
    for (final part in (value as String? ?? '').split(','))
      ?double.tryParse(part),
  ];
}
