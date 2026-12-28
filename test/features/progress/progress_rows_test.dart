import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/calculations_progress.dart';
import 'package:zenith/domain/profile.dart';
import 'package:zenith/features/progress/progress_axis.dart';
import 'package:zenith/features/progress/progress_line.dart';
import 'package:zenith/features/progress/progress_rows.dart';
import 'package:zenith/ui/surfaces.dart';

import '../../helpers/progress_fixtures.dart';
import '../../helpers/redesign_checks.dart';

void main() {
  testWidgets('a long break from just one exercise folds only its row', (
    tester,
  ) async {
    final today = DateTime(2026, 12, 22);
    final progress = progressOfWorkout(
      [
        for (var i = 30; i >= 0; i--)
          timeOf(today.subtract(Duration(days: i * 7)), {
            if (i == 30 || i == 0) bench: lifted(50, [8]),
            rower: rowed(600),
          }),
      ],
      'mixed',
      today: today,
    )!;
    await pumpZ(
      tester,
      ProgressRows(
        progress: progress,
        axis: ProgressAxis.around(total: 31, chosen: 30),
        chosen: 30,
        unit: WeightUnit.kg,
        today: today,
        onChosen: (_) {},
      ),
    );
    final lines = tester
        .widgetList<CustomPaint>(find.byType(CustomPaint))
        .map((paint) => paint.painter)
        .whereType<ProgressLinePainter>();
    expect(
      lines.map((line) => line.gaps),
      unorderedEquals([
        [(0, 30)],
        isEmpty,
      ]),
    );
  });

  testWidgets('a row says what was done and how it changed, or not done', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final today = DateTime(2026, 12, 22);
    final progress = progressOfWorkout(
      [
        timeOf(DateTime(2026, 12, 2), {
          bench: lifted(50, [8]),
        }),
        timeOf(DateTime(2026, 12, 9), {rower: rowed(600)}),
        timeOf(DateTime(2026, 12, 16), {
          bench: lifted(47.5, [8]),
          rower: rowed(600),
        }),
      ],
      'mixed',
      today: today,
    )!;
    await pumpZ(
      tester,
      ProgressRows(
        progress: progress,
        axis: ProgressAxis.around(total: 3, chosen: 2),
        chosen: 2,
        unit: WeightUnit.kg,
        today: today,
        onChosen: (_) {},
      ),
    );

    final pills = tester.widgetList<ZChangePill>(find.byType(ZChangePill));
    expect(pills.map((p) => (p.text, p.better, p.outlined)), [
      ('−2.5 kg', false, true),
      ('Same', false, false),
    ]);
    final chart = tester.getSemantics(find.bySemanticsLabel('Bench press'));
    expect(chart.value, 'Wed 16 Dec, 47.5 kg × 8, −2.5 kg');
    expect(chart.decreasedValue, 'Wed 9 Dec, not done');
    semantics.dispose();
  });
}
