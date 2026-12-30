import 'package:zenith/features/strength/waves_card.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/app/app_state.dart';
import 'package:zenith/app/card_route.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/domain/insights.dart';
import 'package:zenith/domain/muscle.dart';
import 'package:zenith/domain/stores.dart';
import 'package:zenith/domain/strength_rings.dart';
import 'package:zenith/features/exercises/exercise_info_page.dart';
import 'package:zenith/ui/controls.dart';
import 'package:zenith/ui/lift_row.dart';
import 'package:zenith/features/strength/rings_card.dart';
import 'package:zenith/features/strength/strength_glow.dart';
import 'package:zenith/features/strength/strength_list.dart';
import 'package:zenith/features/strength/strength_page.dart';
import 'package:zenith/features/strength/waves_graph.dart';

import '../../helpers/redesign_checks.dart';
import '../../helpers/rings.dart';
import '../insights/insights_harness.dart' show FakeInsights, withInsights;
import 'strength_harness.dart';

List<LiftRow> _rows(WidgetTester tester) =>
    tester.widgetList<LiftRow>(find.byType(LiftRow)).toList();

/// The page over 4 weeks, which has the waves. 7 days has the rings.
Future<void> _pumpWaves(
  WidgetTester tester, {
  Muscle? muscle,
  Size size = const Size(390, 1500),
  double textScale = 1,
  bool pounds = false,
}) async {
  await pumpPage(
    tester,
    StrengthPage(muscle: muscle),
    size: size,
    textScale: textScale,
    pounds: pounds,
  );
  AppState.of(tester.element(find.byType(StrengthPage))).timeframe.value =
      Timeframe.weeks4;
  await tester.pumpAndSettle();
}

Future<void> _all(WidgetTester tester) async {
  await tapLabel(tester, 'Timeframe, now 4 weeks. Change it');
  await tapLabel(tester, 'All');
}

void main() {
  testWidgets('opens with the muscle of the route and filters by chip', (
    tester,
  ) async {
    await _pumpWaves(tester, muscle: Muscle.quads);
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
    await _pumpWaves(tester);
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
    expect(find.byType(ExerciseInfoPage), findsOneWidget);
  });

  testWidgets('scrolls up to the card from a row far down', (tester) async {
    await _pumpWaves(tester, size: const Size(390, 500));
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
    await _pumpWaves(tester);
    await tapLabel(tester, RegExp(r'^Bench press, \d'));
    await tapLabel(tester, 'Close');
    expect(find.text('Open exercise'), findsNothing);

    await tapLabel(tester, RegExp(r'^Bench press, \d'));
    await tester.tap(find.byType(WavesGraph));
    await tester.pumpAndSettle();
    expect(find.text('Open exercise'), findsNothing);
  });

  testWidgets('keeps the hill alone after a tap on Overall', (tester) async {
    await _pumpWaves(tester);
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
    await _pumpWaves(tester);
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
    await _pumpWaves(tester);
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
    await _pumpWaves(tester);

    await tapLabel(tester, 'Timeframe, now 4 weeks. Change it');
    await tapLabel(tester, '6 months');

    expect(
      find.bySemanticsLabel('Timeframe, now 6 months. Change it'),
      findsOneWidget,
    );
  });

  testWidgets('has words for a muscle without data', (tester) async {
    await _pumpWaves(tester, muscle: Muscle.glutes);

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
    await _pumpWaves(tester);

    await expectAccessibleTargets(tester);
  });

  for (final (size, scale) in [
    (const Size(360, 780), 2.0),
    (const Size(320, 568), 1.0),
  ]) {
    testWidgets('fits ${size.width} wide at $scale text', (tester) async {
      await _pumpWaves(tester, size: size, textScale: scale, pounds: true);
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
    await _pumpWaves(tester);
    await tapLabel(tester, RegExp(r'^Bench press, \d'));

    for (final below in [find.byType(LiftRow), find.text('Open exercise')]) {
      expect(
        find.ancestor(of: below.first, matching: find.byType(BelowCard)),
        findsOneWidget,
      );
    }
  });

  group('7 days', () {
    AppStores stores(StrengthRings rings) {
      final real = sampleStores();
      final insights = FakeInsights(real.insights)..ringsShown = rings;
      return withInsights(real, insights);
    }

    Future<void> pump(
      WidgetTester tester,
      StrengthRings rings, {
      Muscle? muscle,
      Size size = const Size(390, 1500),
      double textScale = 1,
    }) async {
      await pumpZ(
        tester,
        StrengthPage(muscle: muscle),
        stores: stores(rings),
        size: size,
        textScale: textScale,
      );
      AppState.of(tester.element(find.byType(StrengthPage))).timeframe.value =
          Timeframe.days7;
      await tester.pumpAndSettle();
    }

    testWidgets('shows the rings and the exercises of the week', (
      tester,
    ) async {
      await pump(tester, ringWeek(RingWeek.full));

      expect(find.byType(RingsCard), findsOneWidget);
      expect(find.byType(WavesGraph), findsNothing);
      expect(find.byType(ZChips<Muscle?>), findsNothing);
      expect(find.text('+1%'), findsOneWidget);
      expect(_rows(tester).first.name, 'Romanian deadlift');
    });

    testWidgets('a muscle shows alone, a second tap brings all back and the '
        'timeframe keeps it', (tester) async {
      await pump(tester, ringWeek(RingWeek.full));

      await tapLabel(tester, RegExp('^Hamstrings, '));
      expect(find.text('Hamstrings, against the last 8 weeks'), findsOneWidget);
      expect(_rows(tester).map((r) => r.name), ['Romanian deadlift']);
      await tapLabel(tester, RegExp('^Hamstrings, '));
      expect(find.text('against the last 8 weeks'), findsOneWidget);

      await tapLabel(tester, RegExp('^Chest, '));
      await tapLabel(tester, 'Timeframe, now 7 days. Change it');
      await tapLabel(tester, '4 weeks');
      expect(find.textContaining('Chest, '), findsOneWidget);
      expect(find.byType(RingsCard), findsNothing);
    });

    testWidgets('opens with the muscle of the route', (tester) async {
      await pump(tester, ringWeek(RingWeek.full), muscle: Muscle.core);

      expect(find.text('Not trained'), findsOneWidget);
      expect(find.text('Core, last 7 days'), findsOneWidget);
      expect(find.byType(LiftRow), findsNothing);
    });

    testWidgets('a row opens its exercise', (tester) async {
      await pump(
        tester,
        ringsOf(
          dots: {Muscle.chest: RingDot.trained},
          exercises: [ringExercise('Bench press', Muscle.chest, 32)],
        ),
      );

      await tester.tap(find.byType(LiftRow));
      await tester.pumpAndSettle();

      expect(find.byType(ExerciseInfoPage), findsOneWidget);
    });

    for (final (width, scale) in [(360.0, 2.0), (320.0, 2.0), (320.0, 1.0)]) {
      testWidgets('fits $width wide at $scale text', (tester) async {
        await pump(
          tester,
          ringsHuge(),
          size: Size(width, 700),
          textScale: scale,
        );
        for (var i = 0; i < 6; i++) {
          await tester.drag(find.byType(ListView), const Offset(0, -500));
          await tester.pump();
          expect(tester.takeException(), isNull);
        }
      });
    }

    testWidgets('has large enough, named targets', (tester) async {
      await pump(tester, ringWeek(RingWeek.jump));

      await expectAccessibleTargets(tester);
    });

    testWidgets('has the rings there at once with reduced motion', (
      tester,
    ) async {
      await expectStillWhenCalm(
        tester,
        const StrengthPage(),
        stores: stores(ringWeek(RingWeek.full)),
      );
    });
  });

  testWidgets('gives the list the timeframe of the page', (tester) async {
    await _pumpWaves(tester);

    final list = tester.widget<StrengthList>(find.byType(StrengthList));

    expect(list.frame, Timeframe.weeks4);
  });

  testWidgets('hands the workouts to the card', (tester) async {
    final stores = sampleStores();
    await stores.phone!.chooseTimeframe(Timeframe.months6);
    await pumpPage(tester, const StrengthPage(), stores: stores);

    expect(
      tester.widget<WavesCard>(find.byType(WavesCard)).trained,
      stores.insights.strength(Timeframe.months6).trained,
    );
  });
}
