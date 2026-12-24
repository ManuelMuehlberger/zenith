import 'muscle.dart';

enum WeightUnit { kg, lb }

enum PlateColours { zenith, competition, iron }

class Profile {
  const Profile({
    required this.name,
    this.figure = FigureShape.female,
    this.unit = WeightUnit.kg,
    this.weeklyGoal = 3,
    this.restSeconds = 120,
    this.vibrate = true,
    this.restTimer = true,
    this.plateColours = PlateColours.zenith,
    // Many gyms have no 15 kg plate, so it is switched on by who has one.
    this.platesOffKg = const [15],
    this.platesOffLb = const [],
  });
  final String name;
  final FigureShape figure;
  final WeightUnit unit;

  /// 1 to 7 workouts.
  final int weeklyGoal;

  /// 0 to 600, in steps of 15.
  final int restSeconds;
  final bool vibrate;

  /// Whether a rest starts after a logged set.
  final bool restTimer;
  final PlateColours plateColours;

  /// The plate sizes that are switched off.
  final List<double> platesOffKg;
  final List<double> platesOffLb;

  Profile copyWith({
    String? name,
    FigureShape? figure,
    WeightUnit? unit,
    int? weeklyGoal,
    int? restSeconds,
    bool? vibrate,
    bool? restTimer,
    PlateColours? plateColours,
    List<double>? platesOffKg,
    List<double>? platesOffLb,
  }) => Profile(
    name: name ?? this.name,
    figure: figure ?? this.figure,
    unit: unit ?? this.unit,
    weeklyGoal: weeklyGoal ?? this.weeklyGoal,
    restSeconds: restSeconds ?? this.restSeconds,
    vibrate: vibrate ?? this.vibrate,
    restTimer: restTimer ?? this.restTimer,
    plateColours: plateColours ?? this.plateColours,
    platesOffKg: platesOffKg ?? this.platesOffKg,
    platesOffLb: platesOffLb ?? this.platesOffLb,
  );
}
