import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/features/mood/mood_legend.dart';

import '../../helpers/redesign_checks.dart';

void main() {
  testWidgets('counts each mood and lets only those that were be tapped', (
    tester,
  ) async {
    final tapped = <int>[];
    await pumpZ(
      tester,
      MoodLegend(moods: const [5, 5, 3], only: null, onTap: tapped.add),
    );

    await tester.tap(find.bySemanticsLabel('Great, 2'));
    await tester.tap(find.bySemanticsLabel('Bad, 0'));

    expect(tapped, [5]);
    expect(
      tester.getCenter(find.text('Great')).dx,
      lessThan(tester.getCenter(find.text('Bad')).dx),
    );
    await expectAccessibleTargets(tester);
  });
}
