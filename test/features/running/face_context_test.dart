import 'package:zenith/features/running/best_views.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/features/running/number_field.dart';

import 'running_harness.dart';

void main() {
  testWidgets('a finished exercise shows the fields of its last set', (
    tester,
  ) async {
    final page = await Running.pump(tester);

    await page.tap('Bench press');

    expect(find.text('Save set 4'), findsOneWidget);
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
}
