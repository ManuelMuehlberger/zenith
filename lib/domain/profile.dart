import 'muscle.dart';

enum WeightUnit { kg, lb }

class Profile {
  const Profile({
    required this.name,
    this.figure = FigureShape.female,
    this.unit = WeightUnit.kg,
    this.weeklyGoal = 3,
    this.restSeconds = 120,
    this.vibrate = true,
  });
  final String name;
  final FigureShape figure;
  final WeightUnit unit;

  /// 1 to 7 workouts.
  final int weeklyGoal;

  /// 0 to 600, in steps of 15.
  final int restSeconds;
  final bool vibrate;

  Profile copyWith({
    String? name,
    FigureShape? figure,
    WeightUnit? unit,
    int? weeklyGoal,
    int? restSeconds,
    bool? vibrate,
  }) => Profile(
    name: name ?? this.name,
    figure: figure ?? this.figure,
    unit: unit ?? this.unit,
    weeklyGoal: weeklyGoal ?? this.weeklyGoal,
    restSeconds: restSeconds ?? this.restSeconds,
    vibrate: vibrate ?? this.vibrate,
  );
}
