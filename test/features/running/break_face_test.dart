import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/ui/training/number_field.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/features/running/break_face.dart';
import 'package:zenith/features/running/card_shell.dart';
import 'package:zenith/theme/zenith_tokens.dart';

import '../../helpers/dark.dart';
import '../../helpers/redesign_checks.dart';
import 'running_harness.dart';

void main() {
  testWidgets('the break card shows the time and what comes next', (
    tester,
  ) async {
    final page = await Running.pump(tester, resting: true);

    expect(find.text('1:12'), findsOneWidget);
    expect(find.text('Set 2 of 3'), findsOneWidget);
    expect(find.textContaining('Log set'), findsNothing);
    await page.pass(const Duration(seconds: 1));
    expect(find.text('1:11'), findsOneWidget);
    await expectAccessibleTargets(tester);
  });

  testWidgets('a break stays on its row while another exercise can be logged', (
    tester,
  ) async {
    final page = await Running.pump(tester, resting: true);

    await page.tap('Incline dumbbell');

    // Only the way back in the header still has the rust.
    final fill = find.descendant(
      of: find.bySemanticsLabel('Current exercise'),
      matching: find.byType(RestFill),
    );
    expect(fill, findsNothing);
    expect(find.text('Skip'), findsNothing);
    expect(
      tester.getSemantics(find.bySemanticsLabel('Overhead press').first).value,
      endsWith(', resting'),
    );
    expect(find.text('Log set 1'), findsOneWidget);
    await page.pass(const Duration(seconds: 10));
    expect(find.text('1:02'), findsOneWidget);
    await page.tap('Overhead press');
    expect(find.text('Skip'), findsOneWidget);
    expect(find.text('1:02'), findsOneWidget);
  });

  testWidgets('the page opened on another exercise leaves the break there', (
    tester,
  ) async {
    await Running.pump(
      tester,
      resting: true,
      prepare: (stores) => stores.session.selectExercise(
        stores.session.current!.exercises.last.id,
      ),
    );

    expect(
      find.descendant(
        of: find.bySemanticsLabel('Current exercise'),
        matching: find.byType(RestFill),
      ),
      findsNothing,
    );
    expect(find.text('1:12'), findsOneWidget);
  });

  testWidgets('"+30 s" extends the rest, "Skip" opens the card', (
    tester,
  ) async {
    final page = await Running.pump(tester, resting: true);

    await page.tap('+30 s');
    expect(find.text('1:42'), findsOneWidget);
    await page.tap('Skip');

    expect(find.byType(RestClock), findsNothing);
    expect(find.text('Log set 2'), findsOneWidget);
  });

  testWidgets('"Skip" is solid white, "+30 s" lets the filling through', (
    tester,
  ) async {
    setPhoneDark(tester);
    await Running.pump(tester, resting: true);

    Color? under(String label) =>
        (tester
                    .widget<Container>(
                      find
                          .ancestor(
                            of: find.text(label),
                            matching: find.byType(Container),
                          )
                          .first,
                    )
                    .decoration!
                as BoxDecoration)
            .color;

    expect(under('Skip'), ZColors.dark.paper);
    expect(under('+30 s')!.a, lessThan(0.2));
  });

  testWidgets('opens by itself at zero', (tester) async {
    final page = await Running.pump(tester, resting: true);

    await page.pass(const Duration(seconds: 73));
    await tester.pumpAndSettle();

    expect(find.byType(RestClock), findsNothing);
    expect(find.text('Log set 2'), findsOneWidget);
  });

  testWidgets('the weight of the next set can be changed ahead', (
    tester,
  ) async {
    final page = await Running.pump(tester, resting: true);

    await page.tap('Change the next set');

    expect(find.byType(NumberField), findsNWidgets(2));
    // Nothing else can be used while the sheet is open.
    expect(find.text('Skip'), findsNothing);
    expect(find.textContaining('Log set'), findsNothing);
  });

  testWidgets('the next set with added weight has a plus', (tester) async {
    final page = await Running.pump(
      tester,
      resting: true,
      prepare: addWeightedPullUps,
    );
    await page.stores.session.selectExercise(page.named('Pull-up').id);
    await tester.pumpAndSettle();

    expect(find.text('+12.5 kg × 8'), findsOneWidget);
  });

  testWidgets('without a new best the filling covers the card', (tester) async {
    await Running.pump(tester, resting: true);

    final card = tester.getRect(find.bySemanticsLabel('Current exercise'));
    final fill = tester.getRect(find.byType(RestFill));
    expect(fill.height, closeTo(card.height, 1));
  });
}
