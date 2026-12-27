import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/ui/training/number_field.dart';
import 'package:zenith/ui/training/number_wheel.dart';
import 'package:zenith/features/running/window_gestures.dart';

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
    // Set 2 had 7 reps last time.
    expect((logged.kg, logged.reps), (42.5, 8));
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
    // Set 3 had 6 reps last time.
    expect((logged.kg, logged.reps), (42.5, 6));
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

  testWidgets('the wheel stops at the dumbbells of the gym', (tester) async {
    final semantics = tester.ensureSemantics();
    final page = await Running.pump(
      tester,
      prepare: (stores) async {
        final profile = stores.profile.profile!;
        await stores.profile.save(
          profile.withDumbbells(profile.dumbbells.withOwn(22.5)),
        );
      },
    );
    await page.stores.session.selectExercise(page.named('Incline dumbbell').id);
    await tester.pumpAndSettle();

    tester.semantics.increase(find.semantics.byLabel('Weight'));
    await tester.pumpAndSettle();

    expect(find.text('22.5'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('the field of added weight has a plus', (tester) async {
    final page = await Running.pump(tester, prepare: addWeightedPullUps);
    await page.stores.session.selectExercise(page.named('Pull-up').id);
    await tester.pumpAndSettle();

    expect(find.text('+12.5'), findsOneWidget);
  });

  testWidgets('another set closes the open wheel of the one before', (
    tester,
  ) async {
    final page = await Running.pump(tester);
    final field = tester.getRect(find.bySemanticsLabel('Reps'));
    await tester.tapAt(field.centerRight - const Offset(24, 0));
    await tester.pumpAndSettle();
    expect(find.byType(NumberWheel), findsOneWidget);

    final exercise = page.named('Overhead press');
    await page.stores.session.logSet(exercise.id, exercise.sets[1].planned);
    page.stores.session.skipRest();
    await tester.pumpAndSettle();

    expect(find.byType(NumberWheel), findsNothing);
  });

  testWidgets('the weight of a barbell cannot be turned to 0', (tester) async {
    await Running.pump(tester);

    final weight = tester.widget<NumberField>(find.byType(NumberField).first);
    expect(weight.min, 5);
  });
  testWidgets('the fields stand in a row the window keeps still on', (
    tester,
  ) async {
    await Running.pump(tester);

    expect(
      find.ancestor(
        of: find.byType(NumberField).first,
        matching: find.byType(TurnRow),
      ),
      findsOneWidget,
    );
  });

  testWidgets('only one wheel is open beside two pairs of fields', (
    tester,
  ) async {
    final page = await Running.pump(tester);
    final semantics = tester.ensureSemantics();
    await page.tap('Set 3, 40 kg × 6');
    final up = tester.getRect(find.bySemanticsLabel('Weight').first);
    final coming = tester.getRect(find.bySemanticsLabel('Reps').last);

    await tester.tapAt(up.centerRight - const Offset(24, 0));
    await tester.pumpAndSettle();
    expect(find.byType(NumberWheel), findsOneWidget);

    // A tap on the other arrows only closes it.
    await tester.tapAt(coming.centerRight - const Offset(24, 0));
    await tester.pumpAndSettle();
    expect(find.byType(NumberWheel), findsNothing);
    semantics.dispose();
  });
}
