import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/features/achievements/achievement_data.dart';
import 'package:zenith/features/achievements/all_medals_page.dart';
import 'package:zenith/features/achievements/medal_grid.dart';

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

    final grid = tester.widget<MedalGrid>(find.byType(MedalGrid));
    expect(grid.awards.map((a) => a.value), ['50', '25', '10', '1', '100']);
    expect(find.text('Workouts'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('50 workouts, 19 Dec'));
    await tester.pumpAndSettle();
    expect(find.text('Done'), findsOneWidget);
  });

  testWidgets('fits large text', (tester) async {
    await expectFitsLargeText(
      tester,
      const AllMedalsPage(kind: AwardKind.record),
      stores: sampleStores(),
    );
  });
}
