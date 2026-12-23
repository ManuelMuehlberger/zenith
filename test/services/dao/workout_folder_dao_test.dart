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
      WorkoutFolder(
        name: 'Folder',
        parentFolderId: 'parent',
        depth: 1,
        orderIndex: 2,
      ),
    );
  });

  test('lists parents before children, each in their order', () async {
    for (final (name, depth, orderIndex) in [
      ('child', 1, 0),
      ('second', 0, 1),
      ('first', 0, 0),
    ]) {
      await dao.insert(
        WorkoutFolder(name: name, depth: depth, orderIndex: orderIndex),
      );
    }

    final folders = await dao.getAllWorkoutFoldersOrdered();

    expect(folders.map((f) => f.name), ['first', 'second', 'child']);
  });
}
