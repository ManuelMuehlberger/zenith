import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/features/achievements/achievement_data.dart';
import 'package:zenith/features/achievements/all_medals_page.dart';
import 'package:zenith/features/achievements/medal_grid.dart';
import 'package:zenith/ui/medals.dart';

import '../../helpers/redesign_checks.dart';
import 'achievements_harness.dart';

void main() {
  testWidgets('shows the reached ones newest first, the open one last', (
    tester,
  ) async {
    await pumpZ(
      tester,
      const AllMedalsPage(kind: AwardKind.workouts),
      stores: sampleStores(),
    );

    final rows = tester.widgetList<MedalGrid>(find.byType(MedalGrid));
    expect(rows.map((row) => row.awards.map((a) => a.value)), [
      ['50', '25', '10'],
      ['1', '100'],
    ]);
    expect(find.text('Workouts'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('50 workouts, 19 Dec'));
    await tester.pumpAndSettle();
    expect(find.text('Done'), findsOneWidget);
  });

  testWidgets('builds the medals of a long list when they scroll in', (
    tester,
  ) async {
    final stores = sampleStores();
    final all = AchievementData.read(stores).reached(AwardKind.record).length;
    await pumpZ(
      tester,
      const AllMedalsPage(kind: AwardKind.record),
      stores: stores,
    );

    expect(find.byType(Medal).evaluate().length, lessThan(all ~/ 2));
    await tester.scrollUntilVisible(
      find.byWidgetPredicate(
        (widget) => widget is MedalGrid && widget.awards.length == all % 3,
      ),
      600,
      scrollable: find.byType(Scrollable),
    );
  });

  testWidgets('fits large text', (tester) async {
    await expectFitsLargeText(
      tester,
      const AllMedalsPage(kind: AwardKind.record),
      stores: sampleStores(),
    );
  });
}
