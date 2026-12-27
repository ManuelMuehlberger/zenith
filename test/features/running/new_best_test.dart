import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/plan.dart';
import 'package:zenith/ui/medals/medal.dart';
import 'package:zenith/ui/medals/turning_medal.dart';

import '../../helpers/medals.dart';
import 'new_best_harness.dart';
import 'running_harness.dart';

void main() {
  forgetMedalsAfterEach();

  testWidgets('a second heavier set earns another new best', (tester) async {
    final page = await logBench(tester);
    expect(find.byType(TurningMedal), findsOneWidget);
    await page.tap('Skip');
    await turnWeight(tester, 65);
    await page.tap('Log set 2');
    await drawMedals(tester);
    expect(find.byType(TurningMedal), findsOneWidget);
    expect(find.text('65 kg × 8'), findsWidgets);
    await page.tap('Skip');
    expect(find.text('Best 65 kg'), findsOneWidget);
  });

  testWidgets('the card says the best and then that the wheel beats it', (
    tester,
  ) async {
    final page = await Running.pump(tester, prepare: startPushDay);

    await turnWeight(tester, 60);
    expect(find.text('Best 60 kg'), findsOneWidget);
    expect(find.byType(Medal), findsNothing);
    await turnWeight(tester, 62.5);
    expect(find.text('New best'), findsOneWidget);
    expect(find.byType(Medal), findsOneWidget);
    await turnWeight(tester, 0);
    expect(find.text('New best'), findsNothing);
    expect(find.textContaining('Best '), findsNothing);
  });

  testWidgets('only a set above every one before it is a new best', (
    tester,
  ) async {
    final page = await logBench(tester);
    expect(find.byType(TurningMedal), findsOneWidget);

    await page.tap('Skip');
    expect(find.byType(TurningMedal), findsNothing);
    expect(find.text('Best 62.5 kg'), findsOneWidget);
    await page.tap('Log set 2');

    expect(find.byType(TurningMedal), findsNothing);
  });

  testWidgets('a set corrected down loses its medal', (tester) async {
    final page = await logBench(tester);
    final bench = page.named('Bench press');

    await page.stores.session.correctSet(
      bench.id,
      bench.sets.first.id,
      const SetEntry.strength(reps: 8, kg: 60),
    );
    await tester.pumpAndSettle();

    expect(find.byType(TurningMedal), findsNothing);
  });

  testWidgets('a removed exercise takes the medal along', (tester) async {
    final page = await logBench(tester);

    await page.stores.session.removeExercise(page.named('Bench press').id);
    await tester.pumpAndSettle();

    expect(find.byType(TurningMedal), findsNothing);
  });

  testWidgets('a warm-up is never a new best', (tester) async {
    final page = await Running.pump(tester, prepare: startPushDay);
    final bench = page.named('Bench press');
    await page.stores.session.setKind(
      bench.id,
      bench.sets.first.id,
      SetKind.warmUp,
    );
    await tester.pumpAndSettle();

    await turnWeight(tester, 62.5);

    expect(find.text('New best'), findsNothing);
    expect(find.text('Best 60 kg'), findsOneWidget);
  });
}
