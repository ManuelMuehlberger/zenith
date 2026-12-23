import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/insights.dart';
import 'package:zenith/domain/plan.dart';
import 'package:zenith/domain/session.dart';

import '../helpers/test_database.dart';
import 'store_fixtures.dart';

void main() {
  useTestDatabase();

  test('the body weight of finishing replaces the one of that day', () async {
    final stores = await openStores();
    await saveProfile(stores);
    await stores.profile.saveBodyWeight(78);
    await stores.session.start(await savedPlan(stores, 'Push'));
    await stores.session.logSet(
      stores.session.current!.exercises.single.id,
      const SetEntry.strength(reps: 8, kg: 60),
    );

    await stores.session.finish(
      const FinishDetails(minutes: 30, bodyWeightKg: 79),
    );

    expect(await countRows('WeightEntry'), 1);
    expect(stores.insights.bodyWeight(Timeframe.days7).latestKg, 79);
  });

  test('a running workout is there after the next start', () async {
    final stores = await openStores();
    await stores.session.start(await savedPlan(stores, 'Push'));

    final next = await restart();

    expect(next.session.current!.name, 'Push');
    expect(next.history.workouts, isEmpty);
    await next.session.discard();
  });

  test('a start on unreadable data fails', () async {
    final stores = await openStores();
    await dropTable('WorkoutTemplate');

    await expectLater(stores.load(), throwsException);
  });
}
