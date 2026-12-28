import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/domain/insights.dart';
import 'package:zenith/features/insights/volume_cards.dart';
import 'package:zenith/theme/zenith_tokens.dart';
import 'package:zenith/ui/charts.dart';

import '../../helpers/contrast.dart';
import '../../helpers/dark.dart';
import 'insights_harness.dart';

final _later = DateTime(2027, 8, 1);

void main() {
  testWidgets('says how the sets of 7 days compare', (tester) async {
    await pumpCard(tester, VolumeTile(data: read(), onTap: () {}));

    expect(find.text('377 reps'), findsOneWidget);
    expect(find.text('More than usual'), findsOneWidget);
  });

  testWidgets('draws 4 weeks with the running one in orange', (tester) async {
    await pumpCard(
      tester,
      VolumeWeeksCard(data: read(Timeframe.weeks4), onTap: () {}),
    );

    final bars = tester.widget<ZBars>(find.byType(ZBars));
    expect(bars.inside, ['221', '285', '255', '377']);
    expect(bars.below, ['1 Dec', '8 Dec', '15 Dec', 'Today']);
    expect(bars.highlighted, {3});
    expect(find.text('285 reps'), findsOneWidget);
    expect(find.text('Your usual amount'), findsOneWidget);
    expect(find.text('usual 220 to 300'), findsOneWidget);
    expect(find.text('Chest'), findsOneWidget);
  });

  testWidgets('draws 6 months and names the busiest week', (tester) async {
    await pumpCard(
      tester,
      VolumeMonthsCard(data: read(Timeframe.months6), onTap: () {}),
    );

    // The weeks from before the first workout are left out, as on the page.
    final values = tester.widget<ZBars>(find.byType(ZBars)).values;
    expect(values, hasLength(VolumeReport.fewestBars));
    expect(values.first, greaterThan(0));
    expect(find.text('280 reps'), findsOneWidget);
    expect(find.text('busiest 379'), findsOneWidget);
  });

  testWidgets('never draws an empty chart', (tester) async {
    for (final frame in [Timeframe.weeks4, Timeframe.months6]) {
      final data = read(frame, sampleStores(SampleVariant.full, _later));
      await pumpCard(
        tester,
        frame == Timeframe.weeks4
            ? VolumeWeeksCard(data: data, onTap: () {})
            : VolumeMonthsCard(data: data, onTap: () {}),
      );

      expect(find.byType(ZBars), findsNothing);
      expect(find.text('0 reps'), findsOneWidget);
      expect(find.text('Not trained lately'), findsOneWidget);
    }
  });

  testWidgets('the usual amount can be told from the card in dark', (
    tester,
  ) async {
    await pumpCard(
      tester,
      inDark(VolumeWeeksCard(data: read(Timeframe.weeks4), onTap: () {})),
    );

    final swatch = tester
        .widgetList<Container>(find.byType(Container))
        .map((box) => box.decoration)
        .whereType<BoxDecoration>()
        .singleWhere(
          (d) => d.borderRadius == const BorderRadius.all(Radius.circular(3)),
        );
    expect(contrastOf(swatch.color!, ZColors.dark.peach), greaterThan(1.3));
    expectTextsRead(tester, find.text('Less than usual'));
  });
}
