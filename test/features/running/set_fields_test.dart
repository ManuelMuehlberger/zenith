import 'package:flutter_test/flutter_test.dart';

import 'running_harness.dart';

void main() {
  testWidgets('a screen reader turns both fields', (tester) async {
    final semantics = tester.ensureSemantics();
    final page = await Running.pump(tester);

    for (final label in ['Weight', 'Reps']) {
      tester.semantics.increase(find.semantics.byLabel(label));
      await tester.pumpAndSettle();
    }
    await page.tap('Log set 2');

    final logged = page.logged('Overhead press').last;
    expect((logged.kg, logged.reps), (42.5, 9));
    semantics.dispose();
  });

  testWidgets('reps are never taken over, a logged weight is', (tester) async {
    final page = await Running.pump(tester);
    final semantics = tester.ensureSemantics();
    await tester.pump();
    tester.semantics.increase(find.semantics.byLabel('Weight'));
    tester.semantics.increase(find.semantics.byLabel('Reps'));
    await tester.pumpAndSettle();
    await page.tap('Log set 2');
    page.stores.session.skipRest();
    await tester.pumpAndSettle();

    await page.tap('Log set 3');

    final logged = page.logged('Overhead press').last;
    expect((logged.kg, logged.reps), (42.5, 8));
    semantics.dispose();
  });

  testWidgets('a turned weight forgets the tapped plates', (tester) async {
    final page = await Running.pump(tester);
    final semantics = tester.ensureSemantics();
    final id = page.named('Overhead press').id;
    page.stores.session.keepPlates(id, [10]);
    await tester.pump();

    tester.semantics.increase(find.semantics.byLabel('Weight'));
    await tester.pumpAndSettle();

    expect(page.stores.session.platesOf(id), isNull);
    semantics.dispose();
  });

  testWidgets('the field of added weight has a plus', (tester) async {
    final page = await Running.pump(tester, prepare: addWeightedPullUps);
    await page.stores.session.selectExercise(page.named('Pull-up').id);
    await tester.pumpAndSettle();

    expect(find.text('+12.5'), findsOneWidget);
  });
}
