import 'package:zenith/ui/controls.dart';
import 'package:zenith/features/running/best_views.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/ui/training/number_field.dart';

import 'running_harness.dart';

void main() {
  testWidgets('a finished exercise shows the fields of its last set', (
    tester,
  ) async {
    final page = await Running.pump(tester);

    await page.tap('Bench press');

    expect(find.text('Save set 4'), findsNothing);
    final semantics = tester.ensureSemantics();
    tester.semantics.increase(find.semantics.byLabel('Reps'));
    await tester.pumpAndSettle();
    expect(find.text('Save set 4'), findsOneWidget);
    tester.semantics.decrease(find.semantics.byLabel('Reps'));
    await tester.pumpAndSettle();
    expect(find.text('Save set 4'), findsNothing);
    semantics.dispose();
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
    await page.tap('Set 4, change the kind of set');
    expect(find.byType(ZSetKinds), findsOneWidget);
    await page.tap('Overhead press');

    expect(find.byType(ZSetKinds), findsNothing);
    semantics.dispose();
  });
}
