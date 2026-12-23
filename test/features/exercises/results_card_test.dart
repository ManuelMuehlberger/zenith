import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/plan.dart';
import 'package:zenith/domain/profile.dart';
import 'package:zenith/domain/session.dart';
import 'package:zenith/features/exercises/results_card.dart';

import '../../helpers/redesign_checks.dart';
import 'exercises_harness.dart';

void main() {
  final stores = sampleStores();
  OwnResults? of(String id, [WeightUnit unit = WeightUnit.kg]) =>
      resultsOf(stores.exercises.byId(id)!, stores.history.workouts, unit);

  test('the best weight and the number of workouts', () {
    expect(of('bench-press'), (best: '60 kg', workouts: 17));
    expect(of('bench-press', WeightUnit.lb)!.best, endsWith(' lb'));
    expect(of('plank'), isNull);
  });

  test('without weights the most reps, for cardio the longest time', () async {
    final data = sampleStores();
    await data.session.startEmpty();
    for (final id in ['push-up', 'exercise-bike']) {
      await data.session.addExercise(data.exercises.byId(id)!);
    }
    final running = data.session.current!.exercises;
    await data.session.logSet(
      running.first.id,
      const SetEntry.strength(reps: 12, kg: 0),
    );
    await data.session.logSet(
      running.last.id,
      const SetEntry.cardio(seconds: 624, level: 5),
    );
    await data.session.finish(const FinishDetails(minutes: 10));

    OwnResults? best(String id) => resultsOf(
      data.exercises.byId(id)!,
      data.history.workouts,
      WeightUnit.kg,
    );

    expect(best('push-up')!.best, '12 reps');
    expect(best('exercise-bike')!.best, '10:24');
  });

  testWidgets('one workout is singular, a tap opens', (tester) async {
    var opened = 0;
    final card = ResultsCard(
      results: (best: '60 kg', workouts: 1),
      onTap: () => opened++,
    );
    await pumpZ(tester, card);

    expect(find.text('workout'), findsOneWidget);
    await tester.tap(find.text('60 kg'));
    expect(opened, 1);
    await expectAccessibleTargets(tester);
    await expectFitsLargeText(tester, card);
  });
}
