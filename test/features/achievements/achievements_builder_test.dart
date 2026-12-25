import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/features/achievements/achievements_builder.dart';
import 'package:zenith/ui/awards.dart';

import '../../helpers/redesign_checks.dart';
import 'achievements_harness.dart';

void main() {
  testWidgets('reads the medals again after a change', (tester) async {
    final stores = oneRecord();
    await pumpZ(
      tester,
      AchievementsBuilder(
        builder: (context, data) =>
            Text('${data.reached(AwardKind.record).length}'),
      ),
      stores: stores,
    );
    expect(find.text('1'), findsOneWidget);

    bench(stores, DateTime(2026, 12, 20, 9), 65);
    await stores.profile.save(stores.profile.profile!);
    await tester.pump();

    expect(find.text('2'), findsOneWidget);
  });
}
