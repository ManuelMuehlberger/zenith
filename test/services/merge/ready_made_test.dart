import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/plan.dart';
import 'package:zenith/services/database_helper.dart';
import 'package:zenith/services/merge/merge_rows.dart';
import 'package:zenith/services/merge/read_rows.dart';
import 'package:zenith/services/merge/ready_made.dart';

import '../../data/store_fixtures.dart';
import '../../helpers/test_database.dart';
import 'merge_fixtures.dart';

void main() {
  useTestDatabase();

  Future<Rows> rows() async => readRows(await DatabaseHelper().database);

  for (final starter in StarterPlan.values) {
    test('what the app adds is ready-made: ${starter.name}', () async {
      final stores = await openStores();
      await saveProfile(stores);
      await stores.plans.addStarter(starter);

      expect(untouchedReadyMade(await rows()), {
        for (final plan in stores.plans.plans) plan.id,
      });
      expect(stores.plans.plans, isNotEmpty);
    });
  }

  test('one that was added after others is ready-made too', () async {
    final stores = await openStores();
    await saveProfile(stores);
    final own = await savedPlan(stores, 'Mine');
    await stores.plans.addStarter(StarterPlan.upperLower);

    final found = untouchedReadyMade(await rows());
    expect(found, hasLength(2));
    expect(found, isNot(contains(own.id)));
  });

  test('a ready-made one stays for a used or changed one', () async {
    final stores = await openStores();
    await saveProfile(stores);
    await stores.plans.addStarter(StarterPlan.fullBody);
    final id = stores.plans.plans.first.id;
    final db = await DatabaseHelper().database;
    // Every value that a person can change, and a use.
    for (final change in [
      "UPDATE WorkoutTemplate SET name = 'Full body B' WHERE id = '$id'",
      "UPDATE WorkoutTemplate SET notes = 'x' WHERE id = '$id'",
      "UPDATE WorkoutTemplate SET folderId = 'f' WHERE id = '$id'",
      "UPDATE WorkoutTemplate SET orderIndex = 1 WHERE id = '$id'",
      "UPDATE WorkoutTemplate SET coverStyle = 'braid' WHERE id = '$id'",
      "UPDATE WorkoutTemplate SET coverColor = 'white' WHERE id = '$id'",
      "UPDATE WorkoutTemplate SET coverImage = 'a.png' WHERE id = '$id'",
      "UPDATE WorkoutTemplate SET lastUsed = '2026' WHERE id = '$id'",
      "UPDATE WorkoutExercise SET notes = 'x' WHERE workoutTemplateId = '$id'",
      "UPDATE WorkoutExercise SET exerciseSlug = 'squat' "
          "WHERE workoutTemplateId = '$id'",
      "UPDATE WorkoutExercise SET weightWay = 'fixed' "
          "WHERE workoutTemplateId = '$id'",
      "UPDATE WorkoutExercise SET orderIndex = 4 - orderIndex "
          "WHERE workoutTemplateId = '$id'",
      "DELETE FROM WorkoutExercise WHERE workoutTemplateId = '$id' "
          'AND orderIndex = 4',
      for (final set in [
        'targetReps = 9',
        'targetWeight = 20',
        'targetRestSeconds = 90',
        "kind = 'warmUp'",
        'targetDurationSeconds = 5',
      ])
        'UPDATE WorkoutSet SET $set WHERE id IN (SELECT s.id FROM WorkoutSet s '
            'JOIN WorkoutExercise e ON e.id = s.workoutExerciseId '
            "WHERE e.workoutTemplateId = '$id' LIMIT 1)",
      'UPDATE UserData SET restSeconds = 60',
      for (final status in [1, 2])
        "INSERT INTO Workout (id, name, status, templateId) "
            "VALUES ('w', 'W', $status, '$id')",
      "INSERT INTO PlanDraft VALUES ('$id', '{}', '2026')",
    ]) {
      expect(untouchedReadyMade(await rows()), contains(id));
      await expectLater(
        db.transaction((txn) async {
          await txn.execute(change);
          expect(
            untouchedReadyMade(await readRows(txn)),
            isNot(contains(id)),
            reason: change,
          );
          throw StateError('back');
        }),
        throwsStateError,
      );
    }
  });

  test('content is told without the ids', () {
    List<Object?> content(String id, {double kg = 60}) {
      final data = Data()..plan(id, 'Push', kg: kg);
      return planContent(
        id,
        exercises: grouped(data['WorkoutExercise'], 'workoutTemplateId'),
        sets: grouped(data['WorkoutSet'], 'workoutExerciseId'),
      );
    }

    expect(content('a'), content('b'));
    expect(content('a'), isNot(content('b', kg: 70)));
  });

  test('rows are listed by their number, then as they are stored', () {
    final sorted = inOrder([
      {'id': 'b', 'orderIndex': 1},
      {'id': 'c', 'orderIndex': 1},
      {'id': 'a', 'orderIndex': 0},
      {'id': 'none', 'orderIndex': null},
    ]);
    expect([for (final row in sorted) row['id']], ['none', 'a', 'b', 'c']);
  });
}
