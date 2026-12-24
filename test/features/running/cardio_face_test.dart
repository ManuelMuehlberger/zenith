import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/features/running/cardio_face.dart';

import '../../helpers/redesign_checks.dart';
import 'running_harness.dart';

Future<Running> _rowing(WidgetTester tester) => Running.pump(
  tester,
  variant: SampleVariant.full,
  prepare: (stores) =>
      stores.session.start(cardioPlan(catalogue(stores, 'Rowing machine'))),
);

double _share(WidgetTester tester) => tester
    .widgetList<CustomPaint>(find.byType(CustomPaint))
    .map((paint) => paint.painter)
    .whereType<CardioTicks>()
    .single
    .share;

void main() {
  testWidgets('start, pause, resume and done log the time', (tester) async {
    final page = await _rowing(tester);
    expect(find.text('0:00'), findsNWidgets(2));
    await expectAccessibleTargets(tester);

    await page.tap('Start');
    await page.pass(const Duration(seconds: 300));
    expect(find.text('5:00'), findsWidgets);
    expect(_share(tester), 0.5);
    await page.tap('Pause');
    await page.pass(const Duration(seconds: 60));
    expect(find.text('5:00'), findsWidgets);
    await page.tap('Resume');
    await page.tap('Done');

    final done = page.logged('Rowing machine').single;
    expect((done.seconds, done.level), (300, 5));
  });

  testWidgets('a tap on the time stops the clock', (tester) async {
    final page = await _rowing(tester);
    await page.tap('Start');

    await page.tap('Time, type it in');

    expect(page.stores.session.cardio!.runningSince, isNull);
  });

  testWidgets('an exercise without a level shows none', (tester) async {
    await Running.pump(tester, variant: SampleVariant.full, prepare: startWalk);

    expect(find.bySemanticsLabel('Level'), findsNothing);
  });

  test('paints again only for a change', () {
    const old = CardioTicks(share: 1, fill: Colors.red, over: Colors.white);

    expect(old.shouldRepaint(old), isFalse);
    expect(
      const CardioTicks(
        share: 1.5,
        fill: Colors.red,
        over: Colors.white,
      ).shouldRepaint(old),
      isTrue,
    );
  });
}
