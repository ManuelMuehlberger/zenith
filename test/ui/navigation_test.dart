import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/insights.dart';
import 'package:zenith/ui/navigation.dart';

import '../helpers/redesign_checks.dart';

void main() {
  testWidgets('the tab bar reports the tapped tab', (tester) async {
    final tapped = <ZTab>[];
    await pumpZ(tester, ZTabBar(selected: ZTab.home, onSelected: tapped.add));

    await tester.tap(find.text('Insights'));

    expect(tapped, [ZTab.insights]);
    expect(tester.getSize(find.byType(ZTabBar)).height, 80);
    await expectAccessibleTargets(tester);
  });

  testWidgets('the running bar shows the rest and opens', (tester) async {
    var taps = 0;
    await pumpZ(
      tester,
      ZRunningBar(
        workoutName: 'Push day',
        title: 'Overhead press',
        subtitle: 'Set 2 of 3',
        cover: const SizedBox.square(dimension: 48),
        rest: const Duration(seconds: 72),
        restShare: 0.5,
        onTap: () => taps++,
      ),
    );

    expect(find.text('1:12'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('^Back to Push day')), findsOneWidget);
    await tester.tap(find.byType(ZRunningBar));
    expect(taps, 1);
  });

  testWidgets('the timeframe circle opens and closes', (tester) async {
    Timeframe? chosen;
    await pumpZ(
      tester,
      ZTimeframeButton(
        value: Timeframe.days7,
        onChanged: (frame) => chosen = frame,
      ),
    );

    await tester.tap(find.text('7d'));
    await tester.pump();
    await tester.tap(find.text('4 weeks'));
    await tester.pump();

    expect(chosen, Timeframe.weeks4);
    expect(find.text('7d'), findsOneWidget);
  });
}
