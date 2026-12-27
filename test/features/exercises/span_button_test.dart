import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/insights.dart';
import 'package:zenith/features/exercises/span_button.dart';

import '../../helpers/redesign_checks.dart';

void main() {
  testWidgets('goes round its choices and is read with the gain', (
    tester,
  ) async {
    final chosen = <Timeframe>[];
    Future<void> pump(Timeframe frame, {String? gain}) => pumpZ(
      tester,
      Center(
        child: SpanButton(
          frame: frame,
          gain: gain,
          words: 'in ${frame.label}',
          onChanged: chosen.add,
        ),
      ),
    );

    await pump(Timeframe.weeks4, gain: '+5 kg');
    expect(
      tester.getSemantics(
        find.bySemanticsLabel('Timeframe, now 4 weeks. Change it'),
      ),
      isSemantics(value: '+5 kg in 4 weeks', isButton: true),
    );
    await expectAccessibleTargets(tester);
    await tester.tap(find.byType(SpanButton));

    await pump(Timeframe.all);
    await tester.tap(find.byType(SpanButton));
    expect(chosen, [Timeframe.months6, Timeframe.days7]);
    // One line alone is still high enough for a finger.
    expect(
      tester.getSize(find.byType(SpanButton)).height,
      greaterThanOrEqualTo(44),
    );
  });
}
