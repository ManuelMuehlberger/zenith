import 'package:zenith/domain/exercise.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/domain/cover.dart';
import 'package:zenith/domain/plan.dart';
import 'package:zenith/domain/plan_saving.dart';

WorkoutPlan _plan({
  String name = 'Push',
  String? folderId,
  CoverStyle style = CoverStyle.rings,
}) => WorkoutPlan(
  id: 'p',
  name: name,
  style: style,
  color: CoverColor.night,
  folderId: folderId,
);

void main() {
  test('a workout without a name is called Workout', () {
    expect(nameToSave(_plan(name: '  ')), 'Workout');
    expect(nameToSave(_plan(name: ' Legs ')), 'Legs');
  });

  test('plans are the same whatever their folder says', () {
    expect(samePlan(_plan(), _plan(folderId: 'a', name: 'Push ')), isTrue);
    expect(samePlan(_plan(), _plan(style: CoverStyle.bloom)), isFalse);
    expect(sameSets(const [SetEntry(reps: 1)], const []), isFalse);
  });

  test('only a folder that is there is stored', () {
    final store = SampleStores().plans;
    final folder = store.folders.first.id;

    expect(planToSave(store, _plan(folderId: folder)).folderId, folder);
    expect(planToSave(store, _plan(folderId: 'gone')).folderId, isNull);
    expect(storedPlan(store, 'push-day')!.name, 'Push day');
    expect(storedPlan(store, 'gone'), isNull);
  });

  test('another kind of set is a change of the plan', () {
    const set = SetEntry.strength(reps: 8, kg: 40);

    expect(sameSets([set], [set.copyWith(kind: SetKind.windDown)]), isFalse);
    expect(sameSets([set], [set.copyWith()]), isTrue);
  });

  test('another way or range is a change of the plan', () {
    WorkoutPlan of(WeightWay way, int? top) => WorkoutPlan(
      id: 'p',
      name: 'Push',
      style: CoverStyle.rings,
      color: CoverColor.night,
      exercises: [
        PlannedExercise(
          id: 'e',
          exercise: const ExerciseInfo(
            id: 'bench',
            name: 'Bench press',
            kind: ExerciseKind.strength,
            equipment: Equipment.barbell,
          ),
          sets: const [SetEntry.strength(reps: 8, kg: 60)],
          restSeconds: 90,
          way: way,
          topReps: top,
        ),
      ],
    );
    final climbs = of(WeightWay.climbs, 12);

    expect(samePlan(climbs, of(WeightWay.climbs, 12)), isTrue);
    expect(samePlan(climbs, of(WeightWay.climbs, 10)), isFalse);
    expect(samePlan(climbs, of(WeightWay.last, 12)), isFalse);
    // An unused range says nothing.
    expect(
      samePlan(of(WeightWay.fixed, 12), of(WeightWay.fixed, null)),
      isTrue,
    );
  });
}
