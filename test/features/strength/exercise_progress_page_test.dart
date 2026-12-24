import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/features/strength/exercise_progress_page.dart';
import 'package:zenith/ui/charts.dart';

import '../../helpers/redesign_checks.dart';
import 'strength_harness.dart';

const _page = ExerciseProgressPage(id: 'bench-press');

ZBars _bars(WidgetTester tester) => tester.widget<ZBars>(find.byType(ZBars));

void main() {
  testWidgets('shows an exercise and switches to another', (tester) async {
    await pumpPage(tester, _page);
    expect(find.text('Bench press'), findsOneWidget);
    expect(find.text('76 kg'), findsOneWidget);

    await tapLabel(tester, 'Choose another lift');
    await tester.tap(find.text('Barbell row'));
    await tester.pumpAndSettle();

    expect(find.text('All lifts'), findsNothing);
    expect(find.text('Barbell row'), findsOneWidget);
  });

  testWidgets('picks a day by dragging and lets it go with the timeframe', (
    tester,
  ) async {
    await pumpPage(tester, _page);
    final chart = tester.getRect(find.byType(ZBars));
    expect(_bars(tester).values.length, lessThanOrEqualTo(36));

    await tester.dragFrom(
      chart.centerRight - const Offset(2, 0),
      Offset(4 - chart.width, 0),
    );
    await tester.pumpAndSettle();
    expect(_bars(tester).selected, 0);
    expect(find.text('Wed 19 Aug'), findsOneWidget);

    await tapLabel(tester, 'Timeframe, now 7 days. Change it');
    await tapLabel(tester, '4 weeks');
    expect(_bars(tester).selected, isNull);
    expect(find.text('in 4 weeks'), findsOneWidget);
  });

  testWidgets('shows pounds', (tester) async {
    await pumpPage(tester, _page, pounds: true);

    expect(find.textContaining(' kg'), findsNothing);
    expect(find.text('168 lb'), findsOneWidget);
  });

  testWidgets('has large enough, named targets', (tester) async {
    await pumpPage(tester, _page);

    await expectAccessibleTargets(tester);
  });

  testWidgets('fits 200% text on 360 wide, also the sheet', (tester) async {
    await pumpPage(tester, _page, size: const Size(360, 780), textScale: 2);
    expect(tester.takeException(), isNull);
    await tapLabel(tester, 'Choose another lift');
    expect(tester.takeException(), isNull);
  });

  testWidgets('shows the end state with reduced motion', (tester) async {
    await expectStillWhenCalm(tester, _page, stores: sampleStores());
  });
}
