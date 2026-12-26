import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/insights.dart';
import 'package:zenith/features/insights/insight_card.dart';
import 'package:zenith/features/insights/insights_data.dart';
import 'package:zenith/features/insights/strength_all_card.dart';
import 'package:zenith/features/insights/strength_card_waves.dart';
import 'package:zenith/theme/palettes.dart';

import '../../helpers/dark.dart';
import '../../helpers/redesign_checks.dart';
import 'insights_harness.dart';

void main() {
  testWidgets('shows the gain over its waves and opens on a tap', (
    tester,
  ) async {
    final data = read(Timeframe.all);
    var opened = false;
    await pumpCard(
      tester,
      StrengthAllCard(data: data, onTap: () => opened = true),
    );

    expect(find.text('since August 2026'), findsOneWidget);
    expect(tester.getSize(find.byType(StrengthAllCard)).height, 180);
    expect(
      find.byWidgetPredicate(
        (w) => w is CustomPaint && w.painter is StrengthCardPainter,
      ),
      findsOneWidget,
    );
    await expectAccessibleTargets(tester);

    await tester.tap(find.text('Strength'));
    expect(opened, isTrue);
  });

  testWidgets('works the waves out once for the same data', (tester) async {
    CardWaves painted() => tester
        .widgetList<CustomPaint>(find.byType(CustomPaint))
        .map((paint) => paint.painter)
        .whereType<StrengthCardPainter>()
        .single
        .picture;
    Future<void> pump(InsightsData data) =>
        pumpCard(tester, StrengthAllCard(data: data, onTap: () {}));

    final data = read(Timeframe.all);
    await pump(data);
    final first = painted();
    await pump(data);
    expect(painted(), same(first));
    await pump(read(Timeframe.all));
    expect(painted(), isNot(same(first)));
  });

  testWidgets('is the start before an exercise was repeated', (tester) async {
    await pumpCard(
      tester,
      StrengthAllCard(
        data: read(Timeframe.all, await oneWorkout()),
        onTap: () {},
      ),
    );

    expect(find.text('Your start'), findsOneWidget);
    expect(find.text('repeat an exercise'), findsOneWidget);
  });

  testWidgets('grows with large text instead of hiding words', (tester) async {
    await pumpCard(
      tester,
      StrengthAllCard(data: read(Timeframe.all), onTap: () {}),
      textScale: 2,
      width: 320,
    );

    expect(tester.takeException(), isNull);
    expect(
      tester.getSize(find.byType(StrengthAllCard)).height,
      greaterThan(180),
    );
  });

  testWidgets('lies on charcoal in dark, also around its arrow', (
    tester,
  ) async {
    await pumpCard(
      tester,
      inDark(StrengthAllCard(data: read(Timeframe.all), onTap: () {})),
    );

    expect(groundsOf(tester, find.text('Strength')), [WaveTones.dark.ground]);
    expect(groundsOf(tester, find.byType(CardArrow)), [WaveTones.dark.ground]);
  });
}
