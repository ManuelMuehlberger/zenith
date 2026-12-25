import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/domain/profile.dart';
import 'package:zenith/features/achievements/achievements_page.dart';
import 'package:zenith/ui/charts.dart';

import '../../helpers/redesign_checks.dart';
import 'achievements_harness.dart';

Future<void> _pump(WidgetTester tester, SampleStores stores) async {
  await pumpZ(
    tester,
    const AchievementsPage(),
    stores: stores,
    size: const Size(390, 2400),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('with nothing there are only the next steps', (tester) async {
    await _pump(tester, sampleStores(SampleVariant.empty));

    expect(find.text('Records'), findsNothing);
    expect(find.text('0 of 3'), findsOneWidget);
    expect(find.text('0 of 1'), findsOneWidget);
    expect(find.byType(Medal), findsNWidgets(2));
  });

  testWidgets('shows the sample records, weeks and workouts', (tester) async {
    await _pump(tester, sampleStores());

    for (final text in ['Front squat', 'Barbell row', 'Bench press']) {
      expect(find.text(text), findsOneWidget);
    }
    expect(find.text('Romanian deadlift'), findsNothing);
    expect(find.text('3 of 7'), findsOneWidget);
    expect(find.text('51 of 100'), findsOneWidget);
    await expectAccessibleTargets(tester);
  });

  testWidgets('one record', (tester) async {
    await _pump(tester, oneRecord());

    expect(find.text('Bench press'), findsOneWidget);
    expect(find.byType(Medal), findsNWidgets(4));
  });

  testWidgets('after a long history only the next steps are open', (
    tester,
  ) async {
    await _pump(tester, everything());

    final medals = tester.widgetList<Medal>(find.byType(Medal));
    expect(medals.where((medal) => medal.progress != null), hasLength(2));
    expect(medals, hasLength(12));
  });

  testWidgets('a tap opens the medal and Done closes it', (tester) async {
    await pumpZ(tester, const AchievementsPage(), stores: sampleStores());

    await tester.tap(find.bySemanticsLabel('Three weeks in a row, 20 Dec'));
    await tester.pumpAndSettle();
    expect(find.text('Sunday 20 December'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Done'));
    await tester.pumpAndSettle();
    expect(find.text('Sunday 20 December'), findsNothing);
  });

  testWidgets('an open medal does not open', (tester) async {
    await pumpZ(tester, const AchievementsPage(), stores: sampleStores());

    await tester.tap(find.text('3 of 7'));
    await tester.pumpAndSettle();

    expect(find.text('Done'), findsNothing);
  });

  testWidgets('follows a change of the unit', (tester) async {
    final stores = oneRecord();
    await _pump(tester, stores);
    expect(find.bySemanticsLabel('Bench press, new best, 60 kg'), findsOne);

    await stores.profile.save(const Profile(name: 'Alex', unit: WeightUnit.lb));
    await tester.pumpAndSettle();

    expect(find.bySemanticsLabel('Bench press, new best, 132.5 lb'), findsOne);
  });

  testWidgets('fits large text and stands still when asked', (tester) async {
    await expectFitsLargeText(
      tester,
      const AchievementsPage(),
      stores: sampleStores(),
    );
    await expectStillWhenCalm(
      tester,
      const AchievementsPage(),
      stores: sampleStores(),
    );
  });
}
