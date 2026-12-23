import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/models/workout_folder.dart';
import 'package:zenith/services/dao/workout_folder_dao.dart';

import '../../helpers/test_database.dart';

void main() {
  useTestDatabase();

  final dao = WorkoutFolderDao();

  test('stores every column', () async {
    await expectStoresEveryColumn(
      dao,
      WorkoutFolder(name: 'Folder', orderIndex: 2),
    );
  });

  test('lists folders in their order, then by name', () async {
    for (final (name, orderIndex) in [('third', 1), ('b', 0), ('A', 0)]) {
      await dao.insert(WorkoutFolder(name: name, orderIndex: orderIndex));
    }

    final folders = await dao.getAllWorkoutFoldersOrdered();

    expect(folders.map((f) => f.name), ['A', 'b', 'third']);
  });
}
