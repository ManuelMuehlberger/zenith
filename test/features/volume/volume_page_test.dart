import 'package:zenith/features/volume/muscle_row.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/domain/insights.dart';
import 'package:zenith/domain/muscle.dart';
import 'package:zenith/features/exercises/exercise_info_page.dart';
import 'package:zenith/features/volume/volume_page.dart';
import 'package:zenith/ui/charts.dart';
import 'package:zenith/ui/figure.dart';

import '../../helpers/redesign_checks.dart';
import 'volume_harness.dart';

/// From the right end of the chart to its left end.
Future<void> _dragToOldest(WidgetTester tester) async {
  final chart = tester.getRect(find.byType(ZBars));
  final gesture = await tester.startGesture(
    chart.centerRight - const Offset(2, 0),
  );
  await gesture.moveBy(const Offset(-40, 0));
  await gesture.moveTo(chart.centerLeft + const Offset(2, 0));
  await gesture.up();
  await tester.pumpAndSettle();
}

FigureSide _side(WidgetTester tester) =>
    tester.widget<BodyFigure>(find.byType(BodyFigure)).side;

void main() {
  testWidgets('filters, turns and clears with the rows', (tester) async {
    await pumpVolume(tester);
    expect(find.text('reps, last 7 days'), findsOneWidget);
    expect(find.text('Show all'), findsNothing);

    await tapLabel(tester, RegExp(r'^Back, \d'));
    expect(find.text('Back, reps, last 7 days'), findsOneWidget);
    expect(find.text('usual 70 to 90'), findsOneWidget);
    expect(find.text('Bench press'), findsNothing);
    expect(find.text('Helps, counts half'), findsWidgets);
    expect(_side(tester), FigureSide.back);

    await tapLabel(tester, 'Show the front');
    expect(_side(tester), FigureSide.front);

    await tapLabel(tester, RegExp(r'^Back, \d'));
    expect(find.text('reps, last 7 days'), findsOneWidget);
    expect(find.text('Bench press'), findsOneWidget);
  });

  testWidgets('filters with the figure and clears with Show all', (
    tester,
  ) async {
    await pumpVolume(tester);

    await tapLabel(tester, 'Chest');
    expect(find.text('Chest, reps, last 7 days'), findsOneWidget);

    await tapLabel(tester, 'Show all');
    expect(find.text('Exercises'), findsOneWidget);
  });

  testWidgets('opens filtered and turned to the muscle of the route', (
    tester,
  ) async {
    await pumpVolume(tester, muscle: Muscle.back);

    expect(find.text('Back, reps, last 7 days'), findsOneWidget);
    expect(_side(tester), FigureSide.back);
  });

  testWidgets('picks the oldest week by dragging', (tester) async {
    final stores = await pumpVolume(tester);
    final oldest = stores.insights.volume(Timeframe.days7).blocks.first;
    await _dragToOldest(tester);

    expect(tester.widget<ZBars>(find.byType(ZBars)).selected, 0);
    expect(oldest.from, DateTime(2026, 8, 19));
    expect(find.text('reps, 19 to 25 Aug'), findsOneWidget);
    expect(find.text('a week'), findsNothing);
  });

  testWidgets('forgets the week with the timeframe and keeps the muscle', (
    tester,
  ) async {
    await pumpVolume(tester, muscle: Muscle.back);
    await _dragToOldest(tester);

    await chooseTimeframe(tester, now: '7 days', next: '4 weeks');

    expect(tester.widget<ZBars>(find.byType(ZBars)).selected, isNull);
    expect(find.text('Back, reps a week, last 4 weeks'), findsOneWidget);
    expect(find.text('a week'), findsOneWidget);
  });

  testWidgets('names the busiest week of six months', (tester) async {
    await pumpVolume(tester);

    await chooseTimeframe(tester, now: '7 days', next: '6 months');

    expect(find.textContaining('Busiest week '), findsOneWidget);
    expect(find.textContaining('usual '), findsNothing);
  });

  testWidgets('draws the weeks since the start over six months', (
    tester,
  ) async {
    await pumpVolume(tester, size: const Size(360, 1700));
    await chooseTimeframe(tester, now: '7 days', next: '6 months');

    final bars = find.byType(ZBars);
    expect(tester.widget<ZBars>(bars).values, hasLength(18));
    final chart = tester.getRect(bars);
    await tester.tapAt(chart.centerLeft + Offset(chart.width / 36, 0));
    await tester.pumpAndSettle();

    expect(tester.widget<ZBars>(bars).selected, 0);
    expect(find.text('reps, 19 to 25 Aug'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('shows weight in pounds with that setting', (tester) async {
    await pumpVolume(tester, pounds: true);

    await tapLabel(tester, 'lb');

    expect(find.text('lb, last 7 days'), findsOneWidget);
    // 18,340 kg
    expect(find.text('40,433'), findsOneWidget);
    expect(find.textContaining(RegExp(r'^usual .* lb$')), findsOneWidget);
    expect(find.textContaining('kg'), findsNothing);
  });

  testWidgets('has no comparison in the first week', (tester) async {
    await pumpVolume(tester, variant: SampleVariant.firstWeek);

    expect(find.text('No comparison yet'), findsOneWidget);
    expect(find.textContaining('usual '), findsNothing);
    expect(find.text('your usual'), findsNothing);
    expect(find.byType(ZBars), findsOneWidget);
  });

  testWidgets('shows no empty chart without any workout', (tester) async {
    await pumpVolume(tester, variant: SampleVariant.empty);

    expect(find.byType(ZBars), findsNothing);
    expect(find.text('Not trained lately'), findsOneWidget);
    expect(find.text('Not trained in these 7 days'), findsOneWidget);
  });

  testWidgets('opens an exercise from its row', (tester) async {
    await pumpVolume(tester);

    await tapLabel(tester, RegExp('Bench press'));

    expect(find.byType(ExerciseInfoPage), findsOneWidget);
  });

  testWidgets('has large enough, named targets', (tester) async {
    await pumpVolume(tester, muscle: Muscle.back);

    await expectAccessibleTargets(tester);
  });

  for (final (size, scale) in [
    (const Size(360, 780), 2.0),
    (const Size(360, 780), 1.3),
    (const Size(320, 568), 1.0),
  ]) {
    testWidgets('fits ${size.width} wide at $scale text', (tester) async {
      await pumpVolume(
        tester,
        muscle: Muscle.back,
        size: size,
        textScale: scale,
      );
      expect(tester.takeException(), isNull);
      for (var i = 0; i < 8; i++) {
        await tester.drag(find.byType(ListView), const Offset(0, -500));
        await tester.pump();
        expect(tester.takeException(), isNull);
      }
    });
  }

  testWidgets('shows the end state with reduced motion', (tester) async {
    await expectStillWhenCalm(
      tester,
      const VolumePage(muscle: Muscle.back),
      stores: sampleStores(),
    );
  });

  testWidgets('Back opens into its parts, a part filters the page', (
    tester,
  ) async {
    await pumpVolume(tester);
    final lats = RegExp(r'^Lats, \d.*part of back$');

    await tapLabel(tester, RegExp(r'^Back, \d'));
    await tapLabel(tester, lats);
    expect(find.text('Lats, reps, last 7 days'), findsOneWidget);
    expect(_side(tester), FigureSide.back);

    await tapLabel(tester, lats);
    expect(find.text('Back, reps, last 7 days'), findsOneWidget);

    await tapLabel(tester, lats);
    await tapLabel(tester, 'Show all');
    expect(find.text('reps, last 7 days'), findsOneWidget);
    expect(find.byType(PartRow), findsNothing);
  });
}
