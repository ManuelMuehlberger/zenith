import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/features/running/cardio_panel.dart';
import 'package:zenith/ui/training.dart';

import '../../helpers/redesign_checks.dart';
import 'running_harness.dart';

/// A workout with the rowing machine only, planned for [seconds].
Future<Running> _rowing(
  WidgetTester tester, {
  int seconds = 600,
  Size size = const Size(390, 1000),
  double textScale = 1,
}) => Running.pump(
  tester,
  variant: SampleVariant.full,
  size: size,
  textScale: textScale,
  prepare: (stores) => stores.session.start(
    cardioPlan(catalogue(stores, 'Rowing machine'), seconds: seconds),
  ),
);

TickDial _dial(WidgetTester tester) => tester.widget(find.byType(TickDial));

void main() {
  testWidgets('starts, pauses, goes on and logs', (tester) async {
    final page = await _rowing(tester);
    expect(find.text('First time'), findsOneWidget);
    expect(find.text('of 10 min'), findsOneWidget);
    expect(find.text('Done'), findsNothing);

    await page.tap('Start');
    await page.pass(const Duration(seconds: 90));
    expect(_dial(tester).value, '1:30');
    expect(_dial(tester).share, 0.15);

    await page.tap('Pause');
    await page.pass(const Duration(seconds: 30));
    expect(_dial(tester).value, '1:30');

    await page.tap('Resume');
    await page.pass(const Duration(seconds: 10));
    await page.tap('Higher level');
    await page.tap('Done');

    final done = page.logged('Rowing machine').single;
    expect((done.seconds, done.level), (100, 6));
    expect(find.text('Finish workout'), findsOneWidget);
  });

  testWidgets('an exercise without a level asks for none', (tester) async {
    final page = await Running.pump(
      tester,
      variant: SampleVariant.full,
      prepare: startWalk,
    );
    expect(find.text('Level'), findsNothing);

    await page.tap('Start');
    await page.pass(const Duration(seconds: 90));
    await page.tap('Done');
    final done = page.logged('Walk').single;
    expect((done.seconds, done.level), (90, 0));
  });

  testWidgets('a typed time is logged with Save', (tester) async {
    final page = await _rowing(tester);
    await page.tap('Start');
    await page.pass(const Duration(seconds: 120));

    await page.tap('Time 2:00, type it in');
    expect(page.stores.session.cardio!.runningSince, isNull);
    await page.tap('More');
    await page.tap('Save');

    expect(page.logged('Rowing machine').single.seconds, 180);
  });

  testWidgets('a logged set is corrected in place', (tester) async {
    final page = await _rowing(tester);
    await page.tap('Time 0:00, type it in');
    await page.tap('Save');
    expect(_dial(tester).value, '10:00');

    await page.tap('Lower level');
    await page.tap('Time 10:00, type it in');
    await page.tap('Less');
    await page.tap('Save');

    final done = page.logged('Rowing machine').single;
    expect((done.seconds, done.level), (540, 4));
    expect(find.text('Start'), findsNothing);
  });

  testWidgets('without a planned time the ticks stay empty', (tester) async {
    final page = await _rowing(tester, seconds: 0);

    await page.tap('Start');
    await page.pass(const Duration(seconds: 75));

    expect(_dial(tester).share, 0);
    expect(_dial(tester).value, '1:15');
    expect(find.textContaining('of '), findsNothing);
  });

  testWidgets('starting the clock ends the rest', (tester) async {
    final page = await Running.pump(
      tester,
      prepare: (stores) async {
        final rowing = catalogue(stores, 'Rowing machine');
        await stores.session.addExercise(rowing);
        await stores.session.selectExercise(
          stores.session.current!.exercises.last.id,
        );
      },
    );
    expect(find.text('Skip'), findsOneWidget);

    await page.tap('Start');

    expect(page.stores.session.rest, isNull);
    expect(find.text('Skip'), findsNothing);
  });

  testWidgets('has named targets and fits large text', (tester) async {
    final page = await _rowing(
      tester,
      size: const Size(360, 780),
      textScale: 2,
    );
    await page.tap('Start');

    expect(tester.takeException(), isNull);
    expect(find.byType(CardioPanel), findsOneWidget);
    // A target half scrolled away would count as too small.
    await tester.drag(
      find.byType(SingleChildScrollView),
      const Offset(0, 1000),
    );
    await tester.pumpAndSettle();
    await expectAccessibleTargets(tester);
  });
}
