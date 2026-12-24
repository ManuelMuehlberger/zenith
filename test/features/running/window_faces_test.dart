import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/features/running/number_field.dart';
import 'package:zenith/dev/sample_stores.dart';

import 'running_harness.dart';

void main() {
  testWidgets('every exercise has its face, and one more when all is done', (
    tester,
  ) async {
    final page = await Running.pump(
      tester,
      variant: SampleVariant.full,
      prepare: (stores) async {
        await stores.session.startEmpty();
        await stores.session.addExercise(catalogue(stores, 'Bench press'));
      },
    );
    expect(find.text('All sets done'), findsNothing);

    while (find.textContaining('Log set').evaluate().isNotEmpty) {
      await tester.tap(find.textContaining('Log set'));
      await tester.pumpAndSettle();
      page.stores.session.skipRest();
      await tester.pumpAndSettle();
    }

    expect(find.text('All sets done'), findsOneWidget);
  });

  testWidgets('the weight sheet in a break shows the fields, no buttons', (
    tester,
  ) async {
    final page = await Running.pump(tester, resting: true);

    await page.tap('Change the next set');

    expect(find.byType(NumberField), findsNWidgets(2));
    expect(find.text('Skip'), findsNothing);
  });
}
