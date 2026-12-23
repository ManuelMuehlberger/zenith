import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/exercise.dart';
import 'package:zenith/domain/insights.dart';
import 'package:zenith/domain/muscle.dart';

import '../helpers/test_database.dart';
import 'store_fixtures.dart';

const _draft = OwnExerciseDraft(
  name: ' Zercher carry ',
  main: Muscle.core,
  helpers: [Muscle.back],
  equipment: Equipment.barbell,
  note: 'Slow.\n\nBrace.',
);

void main() {
  useTestDatabase();

  test('all bundled exercises are there, most used first', () async {
    final stores = await openStores();
    expect(stores.exercises.all, hasLength(310));
    final names = [for (final e in stores.exercises.all) e.name];
    expect(names, [...names]..sort());

    await writeWorkout(
      stores,
      'a',
      DateTime(2026, 12, 1),
      exercises: [
        exerciseWith([done(8, 60)], slug: 'squat', workoutId: 'a'),
      ],
    );

    expect(stores.exercises.all.first.id, 'squat');
  });

  test('searches, filters and offers alternatives', () async {
    final stores = await openStores();
    final found = stores.exercises.search(
      'sqaut',
      equipment: Equipment.barbell,
      muscle: Muscle.quads,
    );

    expect(found.map((e) => e.id), contains('squat'));
    expect(
      stores.exercises.search('', cardioOnly: true).map((e) => e.kind),
      everyElement(ExerciseKind.cardio),
    );
    final alternatives = stores.exercises.alternativesFor('bench-press');
    expect(alternatives, hasLength(2));
    expect(alternatives.map((e) => e.main), everyElement(Muscle.chest));
    expect(stores.exercises.alternativesFor('stationary-bike'), isEmpty);
    expect(stores.exercises.isNameTaken(' bench PRESS '), isTrue);
    expect(stores.exercises.byId('missing'), isNull);
  });

  test('an own exercise is created and changed', () async {
    final stores = await openStores();

    final created = await stores.exercises.create(_draft);

    final loaded = (await restart()).exercises.byId(created.id)!;
    expect((loaded.name, loaded.isOwn), ('Zercher carry', true));
    expect((loaded.main, loaded.equipment), (Muscle.core, Equipment.barbell));
    expect(loaded.helpers, [Muscle.back]);
    expect(loaded.note, _draft.note);

    await stores.exercises.update(
      created.id,
      const OwnExerciseDraft(name: 'Bike', kind: ExerciseKind.cardio),
    );

    final changed = stores.exercises.byId(created.id)!;
    expect(
      (changed.name, changed.kind, changed.main),
      ('Bike', ExerciseKind.cardio, null),
    );
    expect(stores.exercises.isNameTaken('Zercher carry'), isFalse);
  });

  test('only own exercises can be changed or deleted', () async {
    final stores = await openStores();

    await expectLater(stores.exercises.delete('squat'), throwsArgumentError);
    await expectLater(
      stores.exercises.update('missing', _draft),
      throwsArgumentError,
    );
  });

  test('a deleted exercise stays in history and can come back', () async {
    final stores = await openStores();
    final own = await stores.exercises.create(_draft);
    await writeWorkout(
      stores,
      'a',
      DateTime(2026, 12, 1),
      exercises: [
        exerciseWith([done(8, 60)], slug: own.id, workoutId: 'a'),
      ],
    );

    final undo = await stores.exercises.delete(own.id);

    expect(stores.exercises.byId(own.id), isNull);
    expect(stores.exercises.all, hasLength(310));
    final past = stores.history.workouts.single.exercises.single.exercise;
    expect((past.name, past.main), ('Zercher carry', Muscle.core));
    expect(past.helpers, [Muscle.back]);
    expect(
      stores.insights.exercise(own.id, Timeframe.days7).exercise.name,
      'Zercher carry',
    );

    await undo();

    expect(stores.exercises.byId(own.id)!.name, 'Zercher carry');
  });

  test('a refused write changes nothing', () async {
    final stores = await openStores();
    final own = await stores.exercises.create(_draft);
    await failWritesTo('Exercise', operation: 'UPDATE');

    await expectLater(stores.exercises.delete(own.id), throwsException);

    expect(stores.exercises.byId(own.id), isNotNull);
  });
}
