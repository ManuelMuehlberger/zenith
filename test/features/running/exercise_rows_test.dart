import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/plan.dart';

import 'running_harness.dart';

void main() {
  testWidgets('says what each closed exercise holds', (tester) async {
    await Running.pump(tester);

    expect(find.text('4 × 8'), findsOneWidget);
    expect(find.text('3 × 10'), findsOneWidget);
    expect(find.bySemanticsLabel('Bench press'), findsOneWidget);
  });

  testWidgets('writes cardio as its time, planned or done', (tester) async {
    final page = await Running.pump(
      tester,
      prepare: (stores) async {
        final rowing = catalogue(stores, 'Rowing machine');
        await stores.session.addExercise(rowing);
      },
    );
    expect(find.text('10 min'), findsOneWidget);

    await page.stores.session.logSet(
      page.named('Rowing machine').id,
      const SetEntry.cardio(seconds: 624, level: 5),
    );
    await tester.pumpAndSettle();

    expect(find.text('10:24'), findsOneWidget);
  });
}
