import 'package:zenith/domain/muscle.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/insights.dart';
import 'package:zenith/domain/profile.dart';
import 'package:zenith/features/volume/volume_controller.dart';
import 'package:zenith/features/volume/volume_hero.dart';
import 'package:zenith/theme/zenith_tokens.dart';
import 'package:zenith/ui/charts.dart';
import 'package:zenith/ui/controls.dart';

import '../../helpers/contrast.dart';
import '../../helpers/dark.dart';
import '../../helpers/redesign_checks.dart';
import 'volume_harness.dart';

Future<VolumeController> _pump(
  WidgetTester tester, {
  int? block,
  double textScale = 1,
  Timeframe frame = Timeframe.weeks4,
  int first = 0,
}) async {
  final controller = VolumeController()..chooseBlock(block);
  await pumpZ(
    tester,
    VolumeHero(
      report: sampleStores().insights.volume(frame, block: block),
      frame: frame,
      first: first,
      weightUnit: WeightUnit.kg,
      today: today,
      controller: controller,
    ),
    textScale: textScale,
  );
  return controller;
}

void main() {
  testWidgets('shows amount, weeks and how it compares', (tester) async {
    await _pump(tester);

    expect(find.text('285'), findsOneWidget);
    expect(find.text('reps a week, last 4 weeks'), findsOneWidget);
    expect(find.text('Your usual amount'), findsOneWidget);
    expect(find.text('usual 220 to 300'), findsOneWidget);
    final bars = tester.widget<ZBars>(find.byType(ZBars));
    expect(bars.values, hasLength(18));
    expect(bars.highlighted, {14, 15, 16, 17});
    expect(bars.describe(17), startsWith('16 to 22 Dec, '));
  });

  testWidgets('starts six months with the first trained week', (tester) async {
    final controller = await _pump(
      tester,
      frame: Timeframe.months6,
      first: 8,
      block: 10,
    );

    final bars = tester.widget<ZBars>(find.byType(ZBars));
    expect(bars.values, hasLength(18));
    // Only the running week is orange, and the picked one is counted from the
    // first bar.
    expect(bars.highlighted, {17});
    expect(bars.selected, 2);
    bars.onSelected!(3);
    expect(controller.block, 11);
  });

  testWidgets('names the dates of a chosen week', (tester) async {
    await _pump(tester, block: 17);

    expect(find.text('reps, 16 to 22 Dec'), findsOneWidget);
  });

  testWidgets('switches the unit', (tester) async {
    final controller = await _pump(tester);

    await tester.tap(find.text('kg'));

    expect(controller.unit, VolumeUnit.kg);
  });

  testWidgets('keeps the segments beside the number', (tester) async {
    await _pump(tester);

    expect(
      tester.getCenter(find.text('kg')).dy,
      closeTo(tester.getCenter(find.text('285')).dy, 1),
    );
  });

  testWidgets('ends the segments at the inner edge of the card', (
    tester,
  ) async {
    await _pump(tester);

    final track = find.descendant(
      of: find.byType(ZSegments<VolumeUnit>),
      matching: find.byType(IntrinsicHeight),
    );
    expect(
      tester.getRect(find.byType(VolumeHero)).right -
          tester.getRect(track).right,
      ZSize.cardPadding - 6,
    );
  });

  testWidgets('wraps with large text', (tester) async {
    await _pump(tester, textScale: 2);

    expect(tester.takeException(), isNull);
  });

  testWidgets('All speaks of its months', (tester) async {
    final report = sampleStores().insights.volume(Timeframe.all);
    Future<void> show(VolumeController controller) => pumpZ(
      tester,
      VolumeHero(
        report: sampleStores().insights.volume(
          Timeframe.all,
          block: controller.block,
        ),
        frame: Timeframe.all,
        weightUnit: WeightUnit.kg,
        today: today,
        controller: controller,
      ),
    );

    await show(VolumeController());

    expect(find.text('reps a week, since Aug 2026'), findsOneWidget);
    expect(find.textContaining('Busiest month '), findsOneWidget);
    var bars = tester.widget<ZBars>(find.byType(ZBars));
    expect(bars.values, hasLength(report.blocks.length));
    expect(bars.describe(0), startsWith('August 2026, '));
    expect(bars.describe(0), endsWith(' a week'));

    await show(VolumeController()..chooseBlock(1));
    expect(find.text('reps a week, September 2026'), findsOneWidget);

    // A block that is gone is no block.
    await show(VolumeController()..chooseBlock(99));
    bars = tester.widget<ZBars>(find.byType(ZBars));
    expect(bars.selected, isNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the usual amount can be told from the card in dark', (
    tester,
  ) async {
    await pumpZ(
      tester,
      inDark(
        VolumeHero(
          report: sampleStores().insights.volume(Timeframe.weeks4),
          frame: Timeframe.weeks4,
          weightUnit: WeightUnit.kg,
          today: today,
          controller: VolumeController(),
        ),
      ),
    );

    final swatch = tester
        .widgetList<Container>(find.byType(Container))
        .map((box) => box.decoration)
        .whereType<BoxDecoration>()
        .singleWhere(
          (d) => d.borderRadius == const BorderRadius.all(Radius.circular(3)),
        );
    expect(contrastOf(swatch.color!, ZColors.dark.peach), greaterThan(1.3));
  });

  testWidgets('names the chosen part', (tester) async {
    await pumpZ(
      tester,
      VolumeHero(
        report: sampleStores().insights.volume(
          Timeframe.days7,
          muscle: Muscle.back,
          part: MusclePart.lats,
        ),
        frame: Timeframe.days7,
        weightUnit: WeightUnit.kg,
        today: today,
        controller: VolumeController(),
      ),
    );

    expect(find.text('Lats, reps, last 7 days'), findsOneWidget);
  });
}
