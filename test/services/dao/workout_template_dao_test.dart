import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/models/workout_template.dart';
import 'package:zenith/services/dao/workout_template_dao.dart';

import '../../helpers/test_database.dart';

void main() {
  useTestDatabase();

  final dao = WorkoutTemplateDao();

  test('stores every column', () async {
    await expectStoresEveryColumn(
      dao,
      WorkoutTemplate(
        name: 'Push',
        description: 'Chest',
        iconCodePoint: 1,
        colorValue: 2,
        folderId: 'folder',
        notes: 'Slow',
        lastUsed: '2026-06-01',
        orderIndex: 3,
        coverStyle: 'rings',
        coverColor: 'night',
      ),
    );
  });

  test('lists templates by folder and order', () async {
    for (final (name, folderId, orderIndex) in [
      ('b2', 'b', 1),
      ('loose', null, 0),
      ('b1', 'b', 0),
      ('a1', 'a', 0),
    ]) {
      await dao.insert(
        WorkoutTemplate(name: name, folderId: folderId, orderIndex: orderIndex),
      );
    }
    List<String> names(List<WorkoutTemplate> templates) => [
      for (final template in templates) template.name,
    ];

    expect(names(await dao.getWorkoutTemplatesByFolderId('b')), ['b1', 'b2']);
    expect(names(await dao.getWorkoutTemplatesWithoutFolder()), ['loose']);
    expect(names(await dao.getAllWorkoutTemplatesOrdered()), [
      'loose',
      'a1',
      'b1',
      'b2',
    ]);
  });
}
