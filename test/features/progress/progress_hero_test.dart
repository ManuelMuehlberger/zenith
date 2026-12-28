import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/calculations_progress.dart';
import 'package:zenith/domain/cover.dart';
import 'package:zenith/domain/history.dart';
import 'package:zenith/domain/profile.dart';
import 'package:zenith/features/progress/progress_axis.dart';
import 'package:zenith/features/progress/progress_hero.dart';
import 'package:zenith/theme/palettes.dart';
import 'package:zenith/theme/zenith_tokens.dart';
import 'package:zenith/ui/icons.dart';

import '../../helpers/progress_fixtures.dart';
import '../../helpers/dark.dart';
import '../../helpers/redesign_checks.dart';

Future<ProgressBarsPainter> _pump(
  WidgetTester tester,
  List<PastWorkout> history, {
  bool dark = false,
  List<int> breaks = const [],
}) async {
  final today = DateTime(2026, 12, 22);
  final progress = progressOfWorkout(history, 'mixed', today: today)!;
  final chosen = history.length - 1;
  await pumpZ(
    tester,
    inDark(
      ProgressHero(
        progress: progress,
        axis: ProgressAxis.around(
          total: history.length,
          chosen: chosen,
          breaks: breaks,
        ),
        chosen: chosen,
        unit: WeightUnit.kg,
        today: today,
        onChosen: (_) {},
        onPage: (_) {},
      ),
      dark: dark,
    ),
  );
  return tester
      .widgetList<CustomPaint>(find.byType(CustomPaint))
      .map((paint) => paint.painter)
      .whereType<ProgressBarsPainter>()
      .single;
}

void main() {
  testWidgets('a gap changes the bars even at equal weights', (tester) async {
    final plain = await _pump(tester, weekly(3));
    final folded = await _pump(tester, weekly(3), breaks: [0, 2]);
    expect(folded.shouldRepaint(plain), isTrue);
    final tops = <double>[];
    expect(
      find.byWidgetPredicate(
        (w) => w is CustomPaint && w.painter is ProgressBarsPainter,
      ),
      paints..everything((method, args) {
        if (method == #clipPath) {
          tops.add((args.first as Path).getBounds().top);
        }
        return true;
      }),
    );
    // As high as the bars: the first is lower than the last one.
    expect(tops.first, greaterThan(tops.last));
    expect(tops.last, greaterThanOrEqualTo(0));
    expect(tester.takeException(), isNull);
  });

  testWidgets('a pause in lifting folds the bars between, with a dot each', (
    tester,
  ) async {
    await _pump(tester, benchPause());
    final pleats = <Rect>[];
    var dots = 0;
    var bars = 0;
    expect(
      find.byWidgetPredicate(
        (w) => w is CustomPaint && w.painter is ProgressBarsPainter,
      ),
      paints..everything((method, args) {
        if (method == #clipPath) pleats.add((args.first as Path).getBounds());
        if (method == #drawCircle) dots++;
        if (method == #drawRRect) bars++;
        return true;
      }),
    );

    expect((bars, dots), (10, 6));
    expect(pleats.length, greaterThan(4));
    expect(pleats.length.isEven, isTrue);
  });

  testWidgets('the chosen bar is white on orange, orange on light cards', (
    tester,
  ) async {
    const z = ZColors.light;
    for (final (color, bar, chosen) in [
      (CoverColor.orange, ChartTones.light.bar, z.card),
      (CoverColor.night, z.dashed, z.card),
      (CoverColor.white, ChartTones.light.bar, z.accent),
    ]) {
      final painter = await _pump(tester, weekly(3, color: color));
      expect((painter.color, painter.chosenColor), (bar, chosen));
    }
  });

  testWidgets('on dark orange keeps its bars, its white one and its arrows', (
    tester,
  ) async {
    const z = ZColors.dark;
    for (final (color, bar, chosen) in [
      (CoverColor.orange, ZArt.light.chart.bar, z.paper),
      (CoverColor.peach, ZArt.dark.chart.barOnPeach, z.accent),
      (CoverColor.night, z.dashed, z.paper),
      (CoverColor.steel, ZArt.dark.chart.bar, z.accent),
    ]) {
      final painter = await _pump(tester, weekly(60, color: color), dark: true);
      expect((painter.color, painter.chosenColor), (bar, chosen));
      final earlier = tester.widget<ZGlyph>(
        find.descendant(
          of: find.bySemanticsLabel('Earlier times'),
          matching: find.byType(ZGlyph),
        ),
      );
      expect(earlier.color, ZArt.dark.covers.looks[color.index].ink);
    }
  });

  testWidgets('says sets where nothing was lifted', (tester) async {
    await _pump(tester, [
      timeOf(DateTime(2026, 12, 16), {
        pullUp: lifted(0, [6, 8]),
      }, minutes: 70),
    ]);

    expect(find.text('2 sets'), findsOneWidget);
    // The minutes stay with their unit.
    expect(find.text('Wed 16 Dec, 1\u00a0h\u00a010\u00a0min'), findsOneWidget);
  });

  testWidgets('a milestone stands on gold before the day', (tester) async {
    final history = weekly(3);
    final progress = progressOfWorkout(
      history,
      'mixed',
      today: DateTime(2026, 12, 22),
    )!;
    await pumpZ(
      tester,
      ProgressHero(
        progress: progress,
        axis: ProgressAxis.around(total: 3, chosen: 2),
        chosen: 2,
        unit: WeightUnit.kg,
        today: DateTime(2026, 12, 22),
        milestone: '50th time',
        onChosen: (_) {},
        onPage: (_) {},
      ),
    );

    expect(find.text('50th time'), findsOneWidget);
  });
}
