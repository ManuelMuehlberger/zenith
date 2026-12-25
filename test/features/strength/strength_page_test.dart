import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/app/card_route.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/domain/muscle.dart';
import 'package:zenith/features/strength/exercise_progress_page.dart';
import 'package:zenith/features/strength/lift_row.dart';
import 'package:zenith/features/strength/strength_glow.dart';
import 'package:zenith/features/strength/strength_page.dart';
import 'package:zenith/features/strength/waves_graph.dart';

import '../../helpers/redesign_checks.dart';
import 'strength_harness.dart';

List<LiftRow> _rows(WidgetTester tester) =>
    tester.widgetList<LiftRow>(find.byType(LiftRow)).toList();

Future<void> _all(WidgetTester tester) async {
  await tapLabel(tester, 'Timeframe, now 7 days. Change it');
  await tapLabel(tester, 'All');
}

void main() {
  testWidgets('opens with the muscle of the route and filters by chip', (
    tester,
  ) async {
    await pumpPage(tester, const StrengthPage(muscle: Muscle.quads));
    expect(find.textContaining('Quads, '), findsOneWidget);
    expect(_rows(tester).map((r) => r.name), ['Front squat', 'Leg press']);

    await tester.ensureVisible(find.text('All'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('All'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Quads, '), findsNothing);
    expect(_rows(tester), hasLength(12));
  });

  testWidgets('shows one exercise alone and opens it from the button', (
    tester,
  ) async {
    await pumpPage(tester, const StrengthPage());
    expect(find.text('Open exercise'), findsNothing);

    await tapLabel(tester, RegExp(r'^Bench press, \d'));
    expect(find.textContaining('Bench press, '), findsWidgets);
    expect(
      _rows(tester).singleWhere((r) => r.highlighted!).name,
      'Bench press',
    );
    expect(find.bySemanticsLabel('Close'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('^Overall, ')), findsNothing);

    await tapLabel(tester, 'Open exercise');
    expect(find.byType(ExerciseProgressPage), findsOneWidget);
  });

  testWidgets('scrolls up to the card from a row far down', (tester) async {
    await pumpPage(tester, const StrengthPage(), size: const Size(390, 500));
    final list = find.byType(Scrollable).first;
    final position = tester.state<ScrollableState>(list).position;
    await tester.drag(list, const Offset(0, -3000));
    await tester.pumpAndSettle();
    expect(find.byType(WavesGraph), findsNothing);

    await tester.tap(find.byType(LiftRow).last);
    await tester.pumpAndSettle();

    expect(position.pixels, 0);
    expect(find.byType(WavesGraph), findsOneWidget);
  });

  testWidgets('brings all back with the close button or a tap', (tester) async {
    await pumpPage(tester, const StrengthPage());
    await tapLabel(tester, RegExp(r'^Bench press, \d'));
    await tapLabel(tester, 'Close');
    expect(find.text('Open exercise'), findsNothing);

    await tapLabel(tester, RegExp(r'^Bench press, \d'));
    await tester.tap(find.byType(WavesGraph));
    await tester.pumpAndSettle();
    expect(find.text('Open exercise'), findsNothing);
  });

  testWidgets('keeps the hill alone after a tap on Overall', (tester) async {
    await pumpPage(tester, const StrengthPage());
    final overall = RegExp('^Overall, ');

    await tapLabel(tester, overall);
    expect(
      tester.getSemantics(find.bySemanticsLabel(overall)),
      isSemantics(isSelected: true),
    );
    await tapLabel(tester, overall);
    expect(
      tester.getSemantics(find.bySemanticsLabel(overall)),
      isSemantics(isSelected: false),
    );
  });

  testWidgets('goes back in time while dragged and returns', (tester) async {
    await pumpPage(tester, const StrengthPage());
    await _all(tester);
    final since = find.textContaining('stronger since');
    expect(since, findsOneWidget);

    final gesture = await tester.startGesture(
      tester.getCenter(find.byType(WavesGraph)),
    );
    await gesture.moveBy(const Offset(-60, 0));
    await gesture.moveBy(const Offset(-20, 0));
    await tester.pump();
    expect(since, findsNothing);
    expect(find.textContaining(RegExp('^(in|on) ')), findsOneWidget);

    await gesture.up();
    await tester.pumpAndSettle();
    expect(since, findsOneWidget);
  });

  testWidgets('switches to the figure, picks a muscle and keeps it', (
    tester,
  ) async {
    await pumpPage(tester, const StrengthPage());
    await tapLabel(tester, 'Show muscles');
    expect(find.byType(StrengthGlow), findsOneWidget);
    expect(find.byType(WavesGraph), findsNothing);

    await tapLabel(tester, RegExp(r'^Chest$'));
    expect(find.textContaining('Chest, '), findsOneWidget);
    await tapLabel(tester, 'Show waves');
    expect(find.textContaining('Chest, '), findsOneWidget);
  });

  testWidgets('keeps the timeframe it shares with the other pages', (
    tester,
  ) async {
    await pumpPage(tester, const StrengthPage());

    await tapLabel(tester, 'Timeframe, now 7 days. Change it');
    await tapLabel(tester, '6 months');

    expect(
      find.bySemanticsLabel('Timeframe, now 6 months. Change it'),
      findsOneWidget,
    );
  });

  testWidgets('has words for a muscle without data', (tester) async {
    await pumpPage(tester, const StrengthPage(muscle: Muscle.glutes));

    expect(find.text('No glutes exercises yet'), findsOneWidget);
    expect(find.byType(LiftRow), findsNothing);
  });

  testWidgets('has only words without any workout', (tester) async {
    await pumpPage(
      tester,
      const StrengthPage(),
      stores: sampleStores(SampleVariant.empty),
    );

    expect(find.text('repeat an exercise first'), findsOneWidget);
    expect(find.byType(WavesGraph), findsNothing);
    expect(find.bySemanticsLabel('Show muscles'), findsNothing);
  });

  testWidgets('has large enough, named targets', (tester) async {
    await pumpPage(tester, const StrengthPage());

    await expectAccessibleTargets(tester);
  });

  for (final (size, scale) in [
    (const Size(360, 780), 2.0),
    (const Size(320, 568), 1.0),
  ]) {
    testWidgets('fits ${size.width} wide at $scale text', (tester) async {
      await pumpPage(
        tester,
        const StrengthPage(),
        size: size,
        textScale: scale,
        pounds: true,
      );
      expect(tester.takeException(), isNull);
      for (var i = 0; i < 10; i++) {
        await tester.drag(find.byType(ListView), const Offset(0, -500));
        await tester.pump();
        expect(tester.takeException(), isNull);
      }
    });
  }

  testWidgets('shows the end state with reduced motion', (tester) async {
    await expectStillWhenCalm(
      tester,
      const StrengthPage(),
      stores: sampleStores(),
    );
  });

  testWidgets('its list waits for the card to land', (tester) async {
    await pumpPage(tester, const StrengthPage());
    await tapLabel(tester, RegExp(r'^Bench press, \d'));

    for (final below in [find.byType(LiftRow), find.text('Open exercise')]) {
      expect(
        find.ancestor(of: below.first, matching: find.byType(BelowCard)),
        findsOneWidget,
      );
    }
  });
}
