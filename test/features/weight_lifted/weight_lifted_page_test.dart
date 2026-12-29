import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/domain/insights.dart';

import 'lifted_harness.dart';

void main() {
  testWidgets('goes from any timeframe to any other, also in between', (
    tester,
  ) async {
    await pumpLifted(tester);
    for (final from in Timeframe.values) {
      for (final to in Timeframe.values) {
        chooseFrame(tester, from);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        chooseFrame(tester, to);
        await tester.pump();
        for (var i = 0; i < 4; i++) {
          await tester.pump(const Duration(milliseconds: 250));
        }
        expect(reportOf(tester).frame, to);
      }
    }
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('fits a small phone with large text, and without a workout', (
    tester,
  ) async {
    for (final variant in [SampleVariant.full, SampleVariant.empty]) {
      await pumpLifted(
        tester,
        variant: variant,
        size: const Size(320, 640),
        textScale: 2,
      );
      for (final frame in Timeframe.values) {
        chooseFrame(tester, frame);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
      await tester.pumpWidget(const SizedBox());
    }
  });
}
