import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/workout_groups.dart';
import 'package:zenith/features/history/workout_filter.dart';
import 'package:zenith/ui/cover.dart';

import '../../helpers/redesign_checks.dart';
import 'history_harness.dart';

void main() {
  testWidgets('has All first, then each workout with its times', (
    tester,
  ) async {
    final groups = workoutGroups(sampleStores().history.workouts);
    final chosen = <WorkoutGroup?>[];
    await pumpCard(
      tester,
      WorkoutFilter(groups: groups, chosen: null, onChosen: chosen.add),
    );

    expect(find.byType(WorkoutCover), findsNWidgets(groups.length));
    expect(
      tester.getTopLeft(find.text('All')).dx,
      lessThan(tester.getTopLeft(find.byType(WorkoutCover).first).dx),
    );
    await tap(tester, timesOfText(groups.first));
    await tap(tester, 'All');
    expect(chosen, [groups.first, null]);
    await expectAccessibleTargets(tester);
  });

  testWidgets('a tap on the chosen one goes back to all', (tester) async {
    final groups = workoutGroups(sampleStores().history.workouts);
    final chosen = <WorkoutGroup?>[];
    await pumpCard(
      tester,
      WorkoutFilter(groups: groups, chosen: groups.first, onChosen: chosen.add),
    );

    await tap(tester, timesOfText(groups.first));

    expect(chosen, [null]);
  });

  test('says how often in words', () {
    final group = workoutGroups(sampleStores().history.workouts).first;

    expect(timesOfText(group), '${group.name}, ${group.times} times');
  });
}
