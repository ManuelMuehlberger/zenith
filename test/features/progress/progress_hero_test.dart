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

import '../../helpers/progress_fixtures.dart';
import '../../helpers/redesign_checks.dart';

Future<ProgressBarsPainter> _pump(
  WidgetTester tester,
  List<PastWorkout> history,
) async {
  final today = DateTime(2026, 12, 22);
  final progress = progressOfWorkout(history, 'mixed', today: today)!;
  final chosen = history.length - 1;
  await pumpZ(
    tester,
    ProgressHero(
      progress: progress,
      axis: ProgressAxis.around(total: history.length, chosen: chosen),
      chosen: chosen,
      unit: WeightUnit.kg,
      today: today,
      onChosen: (_) {},
      onPage: (_) {},
    ),
  );
  return tester
      .widgetList<CustomPaint>(find.byType(CustomPaint))
      .map((paint) => paint.painter)
      .whereType<ProgressBarsPainter>()
      .single;
}

void main() {
  testWidgets('the chosen bar is white on orange, orange on light cards', (
    tester,
  ) async {
    const z = ZColors.light;
    for (final (color, bar, chosen) in [
      (CoverColor.orange, ChartPalette.bar, z.card),
      (CoverColor.night, z.dashed, z.card),
      (CoverColor.white, ChartPalette.bar, z.accent),
    ]) {
      final painter = await _pump(tester, weekly(3, color: color));
      expect((painter.color, painter.chosenColor), (bar, chosen));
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
