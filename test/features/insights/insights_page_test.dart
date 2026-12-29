import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/domain/insights.dart';
import 'package:zenith/features/insights/strength_all_card.dart';
import 'package:zenith/features/insights/all_tiles.dart';
import 'package:zenith/domain/exercise.dart';
import 'package:zenith/domain/muscle.dart';
import 'package:zenith/features/body_weight/body_weight_page.dart';
import 'package:zenith/features/history/history_page.dart';
import 'package:zenith/features/history/past_workout_page.dart';
import 'package:zenith/features/insights/insights_page.dart';
import 'package:zenith/features/insights/mood_card.dart';
import 'package:zenith/features/mood/mood_art.dart';
import 'package:zenith/features/mood/mood_page.dart';
import 'package:zenith/features/strength/strength_page.dart';
import 'package:zenith/features/strength/waves_flight.dart';
import 'package:zenith/features/volume/volume_page.dart';
import 'package:zenith/features/weight_lifted/weight_lifted_page.dart';
import 'package:zenith/ui/navigation.dart';
import 'package:zenith/ui/surfaces.dart';

import '../../helpers/mood_history.dart';
import '../../helpers/redesign_checks.dart';
import 'insights_harness.dart';

const _variants = [
  SampleVariant.full,
  SampleVariant.running,
  SampleVariant.empty,
  SampleVariant.firstDay,
  SampleVariant.firstWeek,
];

void _back(WidgetTester tester) =>
    Navigator.of(tester.element(find.byType(Scaffold).last)).pop();

void main() {
  testWidgets('it ends as the page of a tab', (tester) async {
    await pumpInsights(tester, stores: sampleStores(), frame: Timeframe.days7);

    expect(tester.widget<ZPage>(find.byType(ZPage)).inTab, isTrue);
  });

  for (final frame in Timeframe.values) {
    for (final variant in _variants) {
      testWidgets('shows ${frame.label} of the ${variant.name} sample', (
        tester,
      ) async {
        await pumpInsights(tester, stores: sampleStores(variant), frame: frame);

        expect(tester.takeException(), isNull);
        expect(find.text('Insights'), findsOneWidget);
        expect(find.text('Body weight'), findsOneWidget);
      });

      testWidgets('fits large text, ${frame.label} ${variant.name}', (
        tester,
      ) async {
        await pumpInsights(
          tester,
          stores: sampleStores(variant),
          frame: frame,
          size: const Size(360, 3000),
          textScale: 2,
        );

        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('has large, named targets over ${frame.label}', (tester) async {
      await pumpInsights(tester, frame: frame);

      await expectAccessibleTargets(tester);
    });
  }

  testWidgets('has large, named targets before the first workout', (
    tester,
  ) async {
    await pumpInsights(tester, stores: sampleStores(SampleVariant.empty));

    await expectAccessibleTargets(tester);
  });

  testWidgets('offers 7 days and All before there is a week', (tester) async {
    await pumpInsights(tester, stores: sampleStores(SampleVariant.firstWeek));

    final button = tester.widget<ZTimeframeButton>(
      find.byType(ZTimeframeButton),
    );
    expect(button.value, Timeframe.days7);
    expect(button.choices, [Timeframe.days7, Timeframe.all]);
  });

  testWidgets('has no timeframe without a workout', (tester) async {
    await pumpInsights(tester, stores: sampleStores(SampleVariant.empty));

    expect(find.byType(ZTimeframeButton), findsNothing);
  });

  testWidgets('shares the chosen timeframe', (tester) async {
    await pumpInsights(tester);

    await tap(tester, 'Timeframe, now 7 days. Change it');
    await tap(tester, '4 weeks');

    expect(appState(tester).timeframe.value, Timeframe.weeks4);
    expect(find.text('11 workouts'), findsOneWidget);
  });

  testWidgets('says that there was no workout in the last 7 days', (
    tester,
  ) async {
    await pumpInsights(
      tester,
      stores: sampleStores(SampleVariant.full, DateTime(2027, 3, 1)),
    );

    expect(find.text('0 workouts'), findsOneWidget);
    expect(find.text('No workouts in the last 7 days'), findsOneWidget);
    expect(find.text('Volume'), findsOneWidget);
    expect(find.text('Strength'), findsOneWidget);
    expect(find.text('Body weight'), findsOneWidget);
  });

  testWidgets('shows the narrow card without a body weight', (tester) async {
    final sample = sampleStores();
    final insights = FakeInsights(sample.insights)..noBodyWeight = true;
    for (final frame in Timeframe.values) {
      await pumpInsights(
        tester,
        stores: withInsights(sample, insights),
        frame: frame,
      );

      expect(find.textContaining(' kg in '), findsNothing);
      expect(find.text('78.4 kg'), findsNothing);
      expect(tester.takeException(), isNull);
    }
  });

  for (final (muscles, text) in [
    (<Muscle>[], null),
    ([Muscle.chest], 'Chest'),
    ([Muscle.chest, Muscle.back], 'Chest, Back'),
    (Muscle.values.sublist(0, 5), 'Chest, Back and 3 more'),
  ]) {
    testWidgets('names ${muscles.length} muscles with less', (tester) async {
      final sample = sampleStores();
      final insights = FakeInsights(sample.insights)..less = muscles;

      await pumpInsights(
        tester,
        stores: withInsights(sample, insights),
        frame: Timeframe.weeks4,
      );

      expect(
        find.text('Less than usual'),
        text == null ? findsNothing : findsOneWidget,
      );
      if (text != null) expect(find.text(text), findsOneWidget);
    });
  }

  testWidgets('reads once for each change, not for each frame', (tester) async {
    final sample = sampleStores();
    final insights = FakeInsights(sample.insights);
    await pumpInsights(tester, stores: withInsights(sample, insights));
    expect(insights.reads, 1);

    appState(tester).timeframe.value = Timeframe.months6;
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pumpAndSettle();
    expect(insights.reads, 2);

    await useLb(sample);
    await tester.pumpAndSettle();
    expect(insights.reads, 3);
    expect(find.text('172.8 lb'), findsOneWidget);
  });

  testWidgets('reads again when the tab is opened on another day', (
    tester,
  ) async {
    var now = sampleDay;
    final sample = SampleStores(now: () => now);
    await pumpInsights(tester, stores: sample);
    appState(tester).tab.value = ZTab.insights;
    await tester.pumpAndSettle();

    now = DateTime(2027, 3, 1);
    appState(tester).tab.value = ZTab.home;
    await tester.pumpAndSettle();

    expect(find.text('0 workouts'), findsOneWidget);
  });

  testWidgets('ends All with the mood, which opens its page', (tester) async {
    await pumpInsights(
      tester,
      frame: Timeframe.all,
      size: const Size(390, 2400),
    );

    await tap(tester, RegExp('^Mood, '));

    expect(find.byType(MoodPage), findsOneWidget);
  });

  testWidgets('has no mood card without moods', (tester) async {
    await pumpInsights(
      tester,
      stores: await oneWorkout(),
      frame: Timeframe.all,
    );

    expect(find.byType(MoodCard), findsNothing);
  });

  testWidgets('opens the page of each card', (tester) async {
    await pumpInsights(tester);

    Future<void> opens(Pattern label, Type page) async {
      await tap(tester, label);
      expect(find.byType(page), findsOneWidget);
      _back(tester);
      await tester.pumpAndSettle();
      expect(find.byType(InsightsPage), findsOneWidget);
    }

    await opens('3 workouts, 2 h 46 min', HistoryPage);
    await opens('Leg day, Yesterday', PastWorkoutPage);
    await opens(RegExp('^Weight lifted'), WeightLiftedPage);
    await opens(RegExp('^Volume'), VolumePage);
    await opens(RegExp('^Strength'), StrengthPage);
    await opens(RegExp('^Body weight'), BodyWeightPage);
  });

  testWidgets('the Strength card becomes its page and comes back', (
    tester,
  ) async {
    await pumpInsights(tester);
    appState(tester).timeframe.value = Timeframe.all;
    await tester.pumpAndSettle();

    await tester.tap(find.bySemanticsLabel(RegExp('^Strength, ')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(WavesFlight), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.byType(StrengthPage), findsOneWidget);
    expect(find.byType(WavesFlight), findsNothing);

    // Also from the figure, which has no waves.
    await tap(tester, 'Show muscles');
    _back(tester);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byType(WavesFlight), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpAndSettle();
    expect(find.byType(StrengthPage), findsNothing);
    expect(find.byType(StrengthAllCard), findsOneWidget);
  });

  testWidgets('a page left in another timeframe just fades', (tester) async {
    await pumpInsights(tester);
    appState(tester).timeframe.value = Timeframe.all;
    await tester.pumpAndSettle();
    await tap(tester, RegExp('^Strength, '));

    appState(tester).timeframe.value = Timeframe.weeks4;
    await tester.pumpAndSettle();
    _back(tester);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byType(WavesFlight), findsNothing);
    await tester.pumpAndSettle();
    expect(find.byType(StrengthPage), findsNothing);
  });

  testWidgets('the Mood card becomes its page with all its mouths', (
    tester,
  ) async {
    await pumpInsights(tester, stores: moodStores(longMoods()));
    appState(tester).timeframe.value = Timeframe.all;
    await tester.pumpAndSettle();
    final flying = find.byWidgetPredicate(
      (w) => w is CustomPaint && w.painter is MoodArtPainter,
    );

    await tester.tap(find.bySemanticsLabel(RegExp('^Mood, ')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    // The page keeps its own back until the card has landed.
    expect(flying, findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.byType(MoodPage), findsOneWidget);
    expect(tester.hasRunningAnimations, isFalse);

    _back(tester);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(flying, findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.byType(MoodPage), findsNothing);
  });

  testWidgets('moves the cards in after a new timeframe only', (tester) async {
    await pumpZ(
      tester,
      const InsightsPage(),
      stores: sampleStores(),
      size: const Size(390, 1300),
    );
    await tester.pump();
    expect(tester.hasRunningAnimations, isFalse);

    appState(tester).timeframe.value = Timeframe.weeks4;
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 40));
    expect(tester.hasRunningAnimations, isTrue);
    await tester.pumpAndSettle();
  });

  testWidgets('shows a new timeframe at once with reduced motion', (
    tester,
  ) async {
    await pumpInsights(tester, calm: true);

    appState(tester).timeframe.value = Timeframe.months6;
    await tester.pump();

    expect(tester.hasRunningAnimations, isFalse);
    expect(find.text('Biggest gain'), findsOneWidget);
  });

  testWidgets('All is there from the first workout on', (tester) async {
    await pumpInsights(tester, stores: await oneWorkout());

    await tap(tester, 'Timeframe, now 7 days. Change it');
    await tap(tester, 'All');

    expect(appState(tester).timeframe.value, Timeframe.all);
    expect(find.byType(StrengthAllCard), findsOneWidget);
    expect(find.text('Your start'), findsOneWidget);
  });

  testWidgets('All without any weights has no Strength card', (tester) async {
    await pumpInsights(
      tester,
      stores: await oneWorkout(ExerciseKind.cardio),
      frame: Timeframe.all,
    );

    expect(tester.takeException(), isNull);
    expect(find.byType(StrengthAllCard), findsNothing);
    expect(find.byType(VolumeAllTile), findsOneWidget);
  });
}
