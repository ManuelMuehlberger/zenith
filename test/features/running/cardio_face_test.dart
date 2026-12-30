import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/domain/profile.dart';
import 'package:zenith/features/running/card_face.dart';
import 'package:zenith/features/running/cardio_face.dart';
import 'package:zenith/features/running/value_panel.dart';
import 'package:zenith/theme/zenith_tokens.dart';
import 'package:zenith/ui/controls.dart';
import 'package:zenith/ui/haptics.dart';
import 'package:zenith/ui/training.dart';

import '../../helpers/dark.dart';
import '../../helpers/redesign_checks.dart';
import 'running_harness.dart';

Future<Running> _rowing(
  WidgetTester tester, {
  int level = 0,
  int highest = 20,
}) => Running.pump(
  tester,
  variant: SampleVariant.full,
  prepare: (stores) async {
    await stores.profile.save(Profile(name: 'Alex', highestLevel: highest));
    await stores.session.start(
      cardioPlan(catalogue(stores, 'Rowing machine'), level: level),
    );
  },
);

double _share(WidgetTester tester) => tester
    .widgetList<CustomPaint>(find.byType(CustomPaint))
    .map((paint) => paint.painter)
    .whereType<CardioTicks>()
    .single
    .share;

void main() {
  testWidgets('a logged set is a closed row, which a tap opens', (
    tester,
  ) async {
    final page = await _rowing(tester);
    await page.tap('Start');
    await page.pass(const Duration(seconds: 45));
    await page.tap('Done');
    await page.tap('Rowing machine');

    expect(find.bySemanticsLabel('Level'), findsNothing);
    expect(find.textContaining('Goal', findRichText: true), findsNothing);
    final semantics = tester.ensureSemantics();

    await page.tap('Edit set 1');
    expect(find.text('Save set 1'), findsNothing);
    tester.semantics.increase(find.semantics.byLabel('Level'));
    await tester.pumpAndSettle();
    expect(find.text('Save set 1'), findsOneWidget);
    await page.tap('Edit set 1');

    expect(find.bySemanticsLabel('Level'), findsNothing);
    expect(find.text('Save set 1'), findsNothing);
    expect(page.logged('Rowing machine').single.level, 5);

    await page.tap('Edit set 1');
    tester.semantics.increase(find.semantics.byLabel('Level'));
    await tester.pumpAndSettle();
    await page.tap('Save set 1');
    expect(page.logged('Rowing machine').single.level, 6);
    expect(find.bySemanticsLabel('Level'), findsNothing);
    semantics.dispose();
  });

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

  testWidgets('with its buttons the whole card has to fit', (tester) async {
    await _rowing(tester);

    final face = tester.widget<FaceView>(find.byType(FaceView)).face;
    expect(face.least, face.height);
  });

  testWidgets('on dark the time stays on white', (tester) async {
    setPhoneDark(tester);
    await _rowing(tester);

    final time = find.descendant(
      of: find.bySemanticsLabel('Time, type it in'),
      matching: find.text('0:00'),
    );
    final box = tester.widget<Container>(
      find.ancestor(of: time, matching: find.byType(Container)).first,
    );
    expect((box.decoration! as BoxDecoration).color, ZColors.dark.paper);
    expect(tester.widget<Text>(time).style!.color, ZColors.dark.onPaper);
    expect(
      tester.widget<Text>(find.text('min')).style!.color,
      ZColors.dark.onPaperSoft,
    );
  });

  testWidgets('a tap on the time stops the clock', (tester) async {
    final page = await _rowing(tester);
    await page.tap('Start');

    await page.tap('Time, type it in');

    expect(
      page.stores.session
          .cardioOf(page.workout.exercises.first.id)!
          .runningSince,
      isNull,
    );
  });

  testWidgets('an exercise without a level shows none', (tester) async {
    await Running.pump(tester, variant: SampleVariant.full, prepare: startWalk);

    expect(find.bySemanticsLabel('Level'), findsNothing);
  });

  test('the lines can be lower', () {
    const tall = CardioTicks(share: 1, fill: Colors.red, over: Colors.white);
    const low = CardioTicks(
      share: 1,
      fill: Colors.red,
      over: Colors.white,
      height: 28,
    );

    expect(low.shouldRepaint(tall), isTrue);
    expect(
      (Canvas canvas) => low.paint(canvas, const Size(300, 28)),
      paints
        ..rrect(rrect: RRect.fromLTRBR(0, 0, 3, 28, const Radius.circular(2))),
    );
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

  testWidgets('a double tap on "Start" does not hit "Done"', (tester) async {
    final page = await _rowing(tester);

    await tester.tap(find.text('Start'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 116));
    await tester.tap(find.text('Done'), warnIfMissed: false);
    await tester.pumpAndSettle();

    expect(page.logged('Rowing machine'), isEmpty);
    expect(page.stores.session.cardio!.runningSince, isNotNull);
  });

  testWidgets('each exercise keeps its own clock', (tester) async {
    final page = await _rowing(tester);
    await page.tap('Start');
    await page.pass(const Duration(seconds: 40));
    await page.stores.session.addExercise(
      catalogue(page.stores, 'Exercise bike'),
    );
    final bike = page.workout.exercises.last.id;

    await page.stores.session.startCardio(bike);
    await page.pass(const Duration(seconds: 100));

    final rowing = page.workout.exercises.first.id;
    final first = page.stores.session.cardioOf(rowing)!;
    expect((first.elapsed.inSeconds, first.runningSince), (40, null));
    expect(page.stores.session.cardio!.exerciseId, bike);
    await tester.pumpAndSettle();
    expect(find.text('0:40'), findsWidgets);
  });

  testWidgets('done is not felt with vibration off', (tester) async {
    final felt = <Object?>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'HapticFeedback.vibrate') felt.add(call.arguments);
        return null;
      },
    );
    addTearDown(() => Haptics.on = true);
    final page = await _rowing(tester);
    Haptics.on = false;

    await page.tap('Start');
    await page.pass(const Duration(seconds: 300));
    await page.tap('Done');

    expect(page.logged('Rowing machine'), hasLength(1));
    expect(felt, isEmpty);
  });

  testWidgets('has no button while the level sheet is open', (tester) async {
    await _rowing(tester);
    final field = tester.getRect(find.bySemanticsLabel('Level'));

    await tester.tapAt(field.centerLeft + const Offset(30, 0));
    await tester.pumpAndSettle();

    expect(find.byType(ValuePanel), findsOneWidget);
    expect(find.text('Start'), findsNothing);
  });

  for (final dark in [false, true]) {
    testWidgets('while it runs no other exercise can be logged, dark $dark', (
      tester,
    ) async {
      setPhoneDark(tester, dark: dark);
      final page = await Running.pump(
        tester,
        prepare: (stores) =>
            stores.session.addExercise(catalogue(stores, 'Rowing machine')),
      );
      final rowing = page.workout.exercises.last;
      final before = page.logged('Overhead press');
      await page.stores.session.startCardio(rowing.id);
      await tester.pumpAndSettle(const Duration(milliseconds: 100));

      final button = find.widgetWithText(ZButton, 'Log set 2');
      expect(tester.widget<ZButton>(button).onPressed, isNull);
      expectTextsRead(tester, button);
      await tester.tap(button, warnIfMissed: false);
      await tester.pump(ZMotion.tapGuard);
      expect(page.logged('Overhead press'), before);

      await page.stores.session.pauseCardio();
      await tester.pumpAndSettle();
      await page.tap('Log set 2');
      expect(page.logged('Overhead press'), hasLength(before.length + 1));
    });
  }

  testWidgets('the field goes up to the highest level of the gym', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await _rowing(tester, level: 20, highest: 24);

    tester.semantics.increase(find.semantics.byLabel('Level'));
    await tester.pumpAndSettle();

    expect(
      tester
          .getSemantics(find.bySemanticsLabel('Level'))
          .getSemanticsData()
          .value,
      '21 level',
    );
    semantics.dispose();
  });

  testWidgets('a level above the highest stays when the knob opens', (
    tester,
  ) async {
    final page = await _rowing(tester, level: 25);

    await page.tap('Level');

    final knob = tester.widget<ZLevelKnob>(find.byType(ZLevelKnob));
    expect((knob.level, knob.highest), (25, 20));
    expect(find.text('25'), findsWidgets);
  });
}
