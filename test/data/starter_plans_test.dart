import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/data/starter_plans.dart';
import 'package:zenith/domain/exercise.dart';
import 'package:zenith/domain/plan.dart';

import '../helpers/test_database.dart';
import 'store_fixtures.dart';

void main() {
  useTestDatabase();

  test('seven workouts of bundled strength exercises', () async {
    final stores = await openStores();

    expect(
      [for (final starter in StarterPlan.values) starterPlans[starter]!.length],
      [3, 2, 2],
    );
    for (final workout in starterPlans.values.expand((list) => list)) {
      for (final (:slug, :sets, :reps) in workout.exercises) {
        final exercise = stores.exercises.byId(slug);
        expect(exercise, isNotNull, reason: slug);
        expect(exercise!.kind, ExerciseKind.strength, reason: slug);
        expect(sets, inInclusiveRange(1, 10));
        expect(reps, inInclusiveRange(1, 50));
      }
    }
  });
}
