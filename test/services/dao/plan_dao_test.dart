import 'package:zenith/services/database_helper.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/models/workout_template.dart';
import 'package:zenith/services/dao/plan_dao.dart';

import '../../helpers/test_database.dart';

void main() {
  useTestDatabase();

  final dao = PlanDao();

  StoredPlan plan(String id, {String? folderId, String? name}) => (
    template: WorkoutTemplate(id: id, name: name ?? id, folderId: folderId),
    exercises: [
      exerciseWith([goal(8, 60), goal(8, 60)], templateId: id),
    ],
  );

  test('saving keeps the columns a plan does not know', () async {
    final stored = plan('a');
    await dao.save([
      (
        template: WorkoutTemplate(
          id: 'a',
          name: 'a',
          description: 'Old',
          notes: 'Slow',
        ),
        exercises: stored.exercises,
      ),
    ]);

    await dao.save([plan('a', name: 'New', folderId: 'missing')]);

    final template = (await dao.readAll()).single.template;
    expect((template.name, template.folderId), ('New', null));
    expect((template.description, template.notes), ('Old', 'Slow'));
    expect((template.orderIndex, template.coverStyle), (0, 'mosaic'));
    expect(await countRows('WorkoutSet'), 2);
  });

  test('a plan goes to the place it names', () async {
    await dao.save([plan('a'), plan('b')]);
    final first = (await dao.readAll()).first;
    await dao.save([plan('a', folderId: 'missing')]);
    await dao.save([
      (
        template: first.template.copyWith(orderIndex: 5),
        exercises: first.exercises,
      ),
    ], keepPlaces: true);

    final stored = await dao.readAll();
    expect([for (final p in stored) p.template.id], ['b', 'a']);
    expect(stored.last.template.orderIndex, 5);
  });

  test('a cover picture goes only when the cover is given', () async {
    WorkoutTemplate template({String? style, String? image}) => WorkoutTemplate(
      id: 'p',
      name: 'Push',
      coverStyle: style,
      coverImage: image,
    );
    Future<String?> stored() async =>
        (await PlanDao().readAll()).single.template.coverImage;
    Future<void> save(WorkoutTemplate template) =>
        PlanDao().save([(template: template, exercises: const [])]);

    await save(template(style: 'rings', image: 'cover_a.jpg'));
    await save(template());
    expect(await stored(), 'cover_a.jpg');

    await save(template(style: 'rings'));
    expect(await stored(), isNull);
  });

  test('several plans are saved together or not at all', () async {
    await failWritesTo('WorkoutSet');

    await expectLater(dao.save([plan('a'), plan('b')]), throwsException);

    expect(await countRows('WorkoutTemplate'), 0);
    expect(await countRows('WorkoutExercise'), 0);
  });

  test('a duplicate has rows of its own', () async {
    await dao.save([plan('a')]);

    await dao.duplicate('a', name: 'copy');

    expect(await countRows('WorkoutSet'), 4);
    expect(await countRows('WorkoutExercise'), 2);
  });

  test('a move numbers only the folder it goes to', () async {
    await dao.save([plan('a'), plan('b'), plan('c')]);
    Future<List<(String, int?)>> places() async => [
      for (final p in await dao.readAll())
        (p.template.id, p.template.orderIndex),
    ];

    final undo = await dao.movePlan('a', before: 'c');
    expect(await places(), [('b', 0), ('a', 1), ('c', 2)]);
    await undo();
    expect(await places(), [('a', 0), ('b', 1), ('c', 2)]);

    // Before one that is not there is the end.
    await dao.movePlan('a', before: 'gone');
    expect(await places(), [('b', 0), ('c', 1), ('a', 2)]);
  });

  group('deleting an own exercise', () {
    Future<void> own() async {
      final db = await DatabaseHelper().database;
      await db.insert('Exercise', {
        'slug': 'custom-own',
        'name': 'Own',
        'primaryMuscleGroup': 'Quads',
        'isCustom': 1,
      });
      await dao.save([
        for (final id in ['a', 'b'])
          (
            template: WorkoutTemplate(id: id, name: id),
            exercises: [
              exerciseWith([goal(8, 60)], slug: 'custom-own', templateId: id),
            ],
          ),
      ]);
    }

    test('takes it out of the plans and marks it, or neither', () async {
      await own();
      await failWritesTo('Exercise', operation: 'UPDATE');

      await expectLater(dao.archiveExercise('custom-own'), throwsException);

      expect(await countRows('WorkoutExercise'), 2);
      expect(await countRows('WorkoutSet'), 2);
    });

    test('Undo leaves out a plan that was deleted since', () async {
      await own();
      final undo = await dao.archiveExercise('custom-own');
      expect(await countRows('WorkoutExercise'), 0);
      await dao.delete('a');

      await undo();

      expect(await countRows('Exercise', 'isArchived = 1'), 0);
      expect(await countRows('WorkoutExercise'), 1);
      expect(await countRows('WorkoutSet'), 1);
    });
  });
}
