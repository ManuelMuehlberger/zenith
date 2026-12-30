import 'dumbbells.dart';
import 'muscle.dart';

enum WeightUnit { kg, lb }

enum PlateColours { zenith, competition, iron }

/// The highest level of the cardio machines of a gym, and what it can be set to.
const usualHighestLevel = 20;
const leastHighestLevel = 5;
const mostHighestLevel = 40;

/// The steps of the rest between sets in seconds, and its longest.
const restStepSeconds = 15;
const mostRestSeconds = 600;

class Profile {
  const Profile({
    required this.name,
    this.figure = FigureShape.female,
    this.unit = WeightUnit.kg,
    this.weeklyGoal = 3,
    this.restSeconds = 120,
    this.vibrate = true,
    this.restSound = false,
    this.restTimer = true,
    this.plateColours = PlateColours.zenith,
    // Many gyms have no 15 kg plate, so it is switched on by who has one.
    this.platesOffKg = const [15],
    this.platesOffLb = const [],
    this.dumbbellsKg = const [],
    this.dumbbellsLb = const [],
    this.highestLevel = usualHighestLevel,
  });
  final String name;
  final FigureShape figure;
  final WeightUnit unit;

  /// 1 to 7 workouts.
  final int weeklyGoal;

  /// 0 to 600, in steps of 15.
  final int restSeconds;
  final bool vibrate;

  /// Whether a sound says that a rest is over.
  final bool restSound;

  /// Whether a rest starts after a logged set.
  final bool restTimer;
  final PlateColours plateColours;

  /// The plate sizes that are switched off.
  final List<double> platesOffKg;
  final List<double> platesOffLb;

  /// The dumbbells of the gym as [Dumbbells] stores them, empty for the usual
  /// ones.
  final List<double> dumbbellsKg;
  final List<double> dumbbellsLb;

  /// The highest level of the cardio machines of the gym.
  final int highestLevel;

  Dumbbells get dumbbells =>
      Dumbbells.of(unit == WeightUnit.kg ? dumbbellsKg : dumbbellsLb, unit);

  /// With [next] for the chosen unit.
  Profile withDumbbells(Dumbbells next) => unit == WeightUnit.kg
      ? copyWith(dumbbellsKg: next.stored)
      : copyWith(dumbbellsLb: next.stored);

  Profile copyWith({
    String? name,
    FigureShape? figure,
    WeightUnit? unit,
    int? weeklyGoal,
    int? restSeconds,
    bool? vibrate,
    bool? restSound,
    bool? restTimer,
    PlateColours? plateColours,
    List<double>? platesOffKg,
    List<double>? platesOffLb,
    List<double>? dumbbellsKg,
    List<double>? dumbbellsLb,
    int? highestLevel,
  }) => Profile(
    name: name ?? this.name,
    figure: figure ?? this.figure,
    unit: unit ?? this.unit,
    weeklyGoal: weeklyGoal ?? this.weeklyGoal,
    restSeconds: restSeconds ?? this.restSeconds,
    vibrate: vibrate ?? this.vibrate,
    restSound: restSound ?? this.restSound,
    restTimer: restTimer ?? this.restTimer,
    plateColours: plateColours ?? this.plateColours,
    platesOffKg: platesOffKg ?? this.platesOffKg,
    platesOffLb: platesOffLb ?? this.platesOffLb,
    dumbbellsKg: dumbbellsKg ?? this.dumbbellsKg,
    dumbbellsLb: dumbbellsLb ?? this.dumbbellsLb,
    highestLevel: highestLevel ?? this.highestLevel,
  );
}
