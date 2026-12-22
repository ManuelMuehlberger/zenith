import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/models/workout_achievement.dart';
import 'package:zenith/services/dao/workout_achievement_dao.dart';

import '../../helpers/test_database.dart';

void main() {
  useTestDatabase();

  final dao = WorkoutAchievementDao();

  WorkoutAchievement achievement(
    String workoutId,
    String title, {
    int day = 1,
  }) => WorkoutAchievement(
    workoutId: workoutId,
    ruleId: 'rule-$title',
    type: WorkoutAchievementType.heavy,
    title: title,
    reason: 'Reason',
    earnedAt: DateTime(2026, 6, day),
    metrics: const {'totalWeight': 10000},
  );

  test('stores every column', () async {
    await expectStoresEveryColumn(dao, achievement('a', 'Heavy'));
  });

  test('groups by workout, in the order they were earned', () async {
    await dao.insert(achievement('a', 'Later', day: 2));
    await dao.insert(achievement('a', 'B'));
    await dao.insert(achievement('a', 'A'));
    await dao.insert(achievement('b', 'Other'));

    final grouped = await dao.getAchievementsByWorkoutIds(['a', 'missing']);

    expect(grouped.keys, ['a']);
    expect(grouped['a']!.map((a) => a.title), ['A', 'B', 'Later']);
  });

  test('replaces the achievements of one workout only', () async {
    await dao.insert(achievement('a', 'Old'));
    await dao.insert(achievement('b', 'Other'));

    await dao.replaceAchievementsForWorkout('a', [achievement('a', 'New')]);

    final titles = (await dao.getAll()).map((a) => a.title);
    expect(titles, unorderedEquals(['Other', 'New']));
  });
}
