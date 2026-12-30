import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/cover.dart';
import 'package:zenith/domain/dumbbells.dart';
import 'package:zenith/domain/exercise.dart';
import 'package:zenith/domain/lighter.dart';
import 'package:zenith/domain/plan.dart';
import 'package:zenith/domain/profile.dart';
import 'package:zenith/domain/session.dart';
import 'package:zenith/domain/wording.dart';

double _less(
  double kg,
  int percent, [
  Equipment equipment = Equipment.barbell,
  WeightUnit unit = WeightUnit.kg,
  Dumbbells? dumbbells,
]) => lighterKg(
  kg,
  percent: percent,
  equipment: equipment,
  unit: unit,
  dumbbells: dumbbells,
);

SessionSet _set(
  double kg, {
  double? logged,
  bool own = false,
  SetKind kind = SetKind.normal,
}) => SessionSet(
  id: '$kg$logged$own',
  planned: SetEntry.strength(reps: 8, kg: kg, kind: kind),
  logged: logged == null ? null : SetEntry.strength(reps: 8, kg: logged),
  hasOwnWeight: own,
);

RunningWorkout _workout(
  List<SessionSet> sets, {
  String id = 'bench-press',
  ExerciseKind kind = ExerciseKind.strength,
  bool takesOver = false,
}) => RunningWorkout(
  id: 'w',
  name: 'Push day',
  style: CoverStyle.rings,
  color: CoverColor.steel,
  startedAt: DateTime(2026),
  currentExerciseId: 'e',
  exercises: [
    SessionExercise(
      id: 'e',
      exercise: ExerciseInfo(
        id: id,
        name: id,
        kind: kind,
        equipment: Equipment.barbell,
      ),
      sets: sets,
      restSeconds: 90,
      takesOverWeight: takesOver,
    ),
  ],
);

List<double> _kg(RunningWorkout workout, int percent) => [
  for (final set in lighterWorkout(
    workout,
    percent: percent,
    unit: WeightUnit.kg,
  ).exercises.single.sets)
    set.planned.kg,
];

void main() {
  test('goes to the nearest weight the equipment has', () {
    expect(_less(52.5, 10), 47.5);
    expect(_less(57.5, 10), 52.5);
    expect(_less(100, 20, Equipment.machine), 80);
    expect(_less(22, 10, Equipment.dumbbell), 20);
    expect(_less(8, 20, Equipment.dumbbell), 6);
  });

  test('in pounds it rounds on the pound grid', () {
    final kg = 135 / weightIn(1, WeightUnit.lb);
    final less = _less(kg, 10, Equipment.barbell, WeightUnit.lb);
    expect(shownWeight(less, WeightUnit.lb), 120);
  });

  test('takes the dumbbells of the gym', () {
    const own = Dumbbells(low: 2, high: 4, heaviest: 30);
    expect(_less(22, 20, Equipment.dumbbell, WeightUnit.kg, own), 18);
  });

  test('never goes up, down to nothing, or below the empty bar', () {
    // 18 is nearest to the 20 the machine has.
    expect(_less(20, 10, Equipment.machine), 20);
    expect(_less(2.5, 20, Equipment.cable), 2.5);
    expect(_less(1, 20, Equipment.dumbbell), 1);
    expect(_less(22.5, 20), 20);
    expect(_less(15, 20), 15);
    expect(_less(52.5, 0), 52.5);
  });

  test('sets to come get lighter, a hand weight stays', () {
    final workout = _workout([_set(100), _set(80, own: true), _set(0)]);
    expect(_kg(workout, 20), [80, 80, 0]);
    expect(_kg(workout, 0), [100, 80, 0]);
  });

  test('what a set takes over from a logged one stays', () {
    final sets = [_set(100, logged: 90), _set(90)];
    expect(_kg(_workout(sets, takesOver: true), 10), [100, 90]);
    expect(_kg(_workout(sets), 10), [100, 80]);
  });

  test('assisted machines and cardio stay as they are', () {
    final helped = _workout([_set(40)], id: 'assisted-pull-up');
    final cardio = _workout([_set(40)], kind: ExerciseKind.cardio);
    for (final workout in [helped, cardio]) {
      expect(_kg(workout, 20), [40]);
      expect(offersLighter(workout), isFalse);
    }
  });

  test('is offered until a set is logged, and only with a weight', () {
    expect(offersLighter(_workout([_set(40)])), isTrue);
    expect(offersLighter(_workout([_set(0)])), isFalse);
    expect(offersLighter(_workout([_set(40, logged: 40), _set(40)])), isFalse);
  });
}
