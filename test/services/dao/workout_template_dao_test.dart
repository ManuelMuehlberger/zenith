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
}
