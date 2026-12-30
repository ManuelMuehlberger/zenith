import 'package:zenith/ui/controls.dart';
import 'package:zenith/features/running/best_views.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/ui/training/number_field.dart';

import 'running_harness.dart';

void main() {
  testWidgets('a finished exercise has no set up', (tester) async {
    final page = await Running.pump(tester);

    await page.tap('Bench press');

    expect(find.byType(NumberField), findsNothing);
    expect(find.byType(ZButton), findsNothing);
    expect(find.textContaining('Goal', findRichText: true), findsNothing);
    for (var set = 1; set <= 4; set++) {
      expect(find.bySemanticsLabel('Edit set $set'), findsOneWidget);
    }
  });

  testWidgets('a logged set opens and closes, and stores nothing', (
    tester,
  ) async {
    final page = await Running.pump(tester);
    await page.tap('Bench press');
    final before = page.workout;
    var writes = 0;
    void count() => writes++;
    page.stores.session.addListener(count);
    final semantics = tester.ensureSemantics();

    await page.tap('Edit set 4');

    expect(find.byType(NumberField), findsNWidgets(2));
    expect(find.text('Logged 62.5 kg × 7'), findsOneWidget);
    expect(find.byType(ZSetKinds), findsOneWidget);
    expect(find.byType(ZButton), findsNothing);
    expect(
      tester.getSemantics(find.bySemanticsLabel('Edit set 4')).value,
      'Logged 62.5 kg × 7',
    );

    await page.tap('Edit set 4');

    expect(find.byType(NumberField), findsNothing);
    expect(find.byType(ZSetKinds), findsNothing);
    expect(writes, 0);
    expect(page.workout.exercises.first.sets, before.exercises.first.sets);
    page.stores.session.removeListener(count);
    semantics.dispose();
  });

  testWidgets('a closed set forgets a change that was not saved', (
    tester,
  ) async {
    final page = await Running.pump(tester);
    await page.tap('Bench press');
    final semantics = tester.ensureSemantics();
    await page.tap('Edit set 4');
    tester.semantics.increase(find.semantics.byLabel('Reps'));
    await tester.pumpAndSettle();
    expect(find.text('Save set 4'), findsOneWidget);

    await page.tap('Edit set 4');
    expect(find.byType(ZButton), findsNothing);
    await page.tap('Edit set 4');

    expect(find.text('Save set 4'), findsNothing);
    expect(page.logged('Bench press').last.reps, 7);
    semantics.dispose();
  });

  testWidgets('a set added after the last one is up as usual', (tester) async {
    final page = await Running.pump(tester);
    await page.tap('Bench press');

    await page.tap('Add a set');

    expect(find.byType(NumberField), findsNWidgets(2));
    expect(find.text('Log set 5'), findsOneWidget);
  });

  testWidgets('knows which field has its sheet open', (tester) async {
    final page = await Running.pump(tester);

    await page.tap('Reps');

    final open = tester
        .widgetList<NumberField>(find.byType(NumberField))
        .map((field) => (field.label, field.open));
    expect(open, [('Weight', false), ('Reps', true)]);
  });

  testWidgets('a break without a new set has no medal', (tester) async {
    await Running.pump(tester, resting: true);

    expect(find.byType(BreakMedal), findsNothing);
  });

  testWidgets('only one row is open, also over exercises', (tester) async {
    final page = await Running.pump(tester);
    final semantics = tester.ensureSemantics();

    await page.tap('Set 2, change the kind of set');
    await page.tap('Bench press');
    await page.tap('Edit set 4');
    expect(find.byType(ZSetKinds), findsOneWidget);
    await page.tap('Overhead press');

    expect(find.byType(ZSetKinds), findsNothing);
    semantics.dispose();
  });
}
