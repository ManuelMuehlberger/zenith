import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/plan.dart';
import 'package:zenith/ui/training.dart';

import 'running_harness.dart';

void main() {
  testWidgets('corrects set 1 while set 3 is open', (tester) async {
    final page = await Running.pump(tester);
    await page.tap('Log set 2');
    final rest = page.stores.session.rest;

    await page.tap('Edit set 1');
    expect(find.text('Save set 1'), findsOneWidget);
    expect(find.text('Skip'), findsNothing);
    await page.tap('Set reps');
    await page.tap('6 reps');
    await page.tap('Save set 1');

    final sets = page.logged('Overhead press');
    expect([for (final set in sets) set.reps], [6, 8]);
    expect(find.text('Log set 3'), findsOneWidget);
    // The rest goes on as it was.
    expect(page.stores.session.rest, same(rest));
    expect(find.text('Skip'), findsOneWidget);
  });

  testWidgets('logs what the wheels show, and carries the weight on', (
    tester,
  ) async {
    final page = await Running.pump(tester);

    await tester.drag(find.byType(NumberWheel).first, const Offset(0, -48));
    await tester.pumpAndSettle();
    await page.tap('Log set 2');

    expect(page.logged('Overhead press').last.kg, 42.5);
    expect(page.named('Overhead press').sets.last.planned.kg, 42.5);
  });

  testWidgets('in lb the wheel leads from a kg weight to round ones', (
    tester,
  ) async {
    final page = await Running.pump(tester, prepare: useLb);
    final wheel = find.byType(NumberWheel).first;
    expect(tester.widget<NumberWheel>(wheel).value, 88);

    await tester.drag(wheel, const Offset(0, -48));
    await tester.pumpAndSettle();

    expect(tester.widget<NumberWheel>(wheel).value, 90);
    await page.tap('Log set 2');
    expect(
      page.logged('Overhead press').last.kg,
      closeTo(90 * 0.45359237, 1e-9),
    );
    // The set before was only looked at.
    expect(page.logged('Overhead press').first.kg, 40);
  });

  testWidgets('keeps a turned wheel while another set is corrected', (
    tester,
  ) async {
    final page = await Running.pump(tester);
    await tester.drag(find.byType(NumberWheel).first, const Offset(0, -48));
    await tester.pumpAndSettle();

    await page.tap('Edit set 1');
    await page.tap('Save set 1');
    await page.tap('Log set 2');

    expect(page.logged('Overhead press').first.kg, 40);
    expect(page.logged('Overhead press').last.kg, 42.5);
  });

  testWidgets('the rest does not disturb a wheel that is dragged', (
    tester,
  ) async {
    final page = await Running.pump(tester);
    final wheel = tester.getCenter(find.byType(NumberWheel).first);
    final finger = await tester.startGesture(wheel);
    await finger.moveBy(const Offset(0, -20));
    await finger.moveBy(const Offset(0, -30));

    await page.pass(const Duration(seconds: 100));
    await finger.moveBy(const Offset(0, -46));
    await finger.up();
    await tester.pumpAndSettle();

    await page.tap('Log set 2');
    expect(page.logged('Overhead press').last.kg, 45);
  });

  testWidgets('a second tap before the next frame logs nothing', (
    tester,
  ) async {
    final page = await Running.pump(tester);

    await tester.tap(find.text('Log set 2'));
    await tester.tap(find.text('Log set 2'));
    await tester.pumpAndSettle();

    expect(page.logged('Overhead press'), hasLength(2));
  });

  testWidgets('adds a set, also after the last one', (tester) async {
    final page = await Running.pump(tester);
    await page.tap('Bench press');
    expect(find.text('Log set 5'), findsNothing);

    await page.tap('Add set');

    expect(page.named('Bench press').sets, hasLength(5));
    expect(find.text('Log set 5'), findsOneWidget);
    expect(
      page.named('Bench press').sets.last.planned,
      isA<SetEntry>().having((set) => set.kg, 'kg', 62.5),
    );
  });
}
