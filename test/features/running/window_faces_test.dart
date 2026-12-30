import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/features/running/card_face.dart';
import 'package:zenith/ui/training/number_field.dart';

import 'running_harness.dart';

void main() {
  testWidgets('extending a break keeps it on its original card', (
    tester,
  ) async {
    final page = await Running.pump(tester, resting: true);
    await page.tap('Incline dumbbell');
    page.stores.session.extendRest();
    await tester.pumpAndSettle();
    expect(find.text('Log set 1'), findsOneWidget);
    await page.tap('Overhead press');
    expect(find.text('1:42'), findsOneWidget);
  });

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

  testWidgets('a card in a sheet has nothing it must show', (tester) async {
    final page = await Running.pump(tester);
    await page.tap('Set 3, 40 kg × 6');
    await tester.tap(find.bySemanticsLabel('Reps').last);
    await tester.pumpAndSettle();

    final face = tester.widget<FaceView>(find.byType(FaceView)).face;
    expect(face.least, 0);
  });

  testWidgets('the sheet of a coming set shows its values', (tester) async {
    final page = await Running.pump(tester);
    final semantics = tester.ensureSemantics();
    await page.tap('Set 3, 40 kg × 6');

    await tester.tap(find.bySemanticsLabel('Reps').last);
    await tester.pumpAndSettle();

    final field = tester.widget<NumberField>(
      find.byWidgetPredicate((w) => w is NumberField && w.label == 'Reps'),
    );
    expect((field.value, field.open), (6, true));
    semantics.dispose();
  });

  testWidgets('a finished exercise has no button and no fields', (
    tester,
  ) async {
    final page = await Running.pump(tester);

    await page.tap('Bench press');

    final face = tester.widget<FaceView>(find.byType(FaceView)).face;
    expect(face.button, isNull);
    expect(face.least, lessThanOrEqualTo(face.height));
    expect(find.byType(NumberField), findsNothing);
  });
}
