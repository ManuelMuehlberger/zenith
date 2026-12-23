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
}
