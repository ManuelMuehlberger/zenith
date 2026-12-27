import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/dev/sample_library_stores.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/features/achievements/achievements_page.dart';
import 'package:zenith/features/achievements/all_medals_page.dart';
import 'package:zenith/features/achievements/medal_cards.dart';
import 'package:zenith/ui/medals.dart';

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
  testWidgets('with nothing there are only the open ones', (tester) async {
    await _pump(tester, sampleStores(SampleVariant.empty));

    expect(find.byType(NewestCard), findsNothing);
    expect(find.text('New bests'), findsNothing);
    expect(find.byType(OpenMedal), findsNWidgets(4));
    expect(find.text('0 of 1'), findsOneWidget);
  });

  testWidgets('shows the newest medal and a card for each kind', (
    tester,
  ) async {
    await _pump(tester, sampleStores());

    final titles = tester
        .widgetList<KindCard>(find.byType(KindCard))
        .map((card) => card.title);
    expect(titles, [
      'New bests',
      'Workouts',
      'Weeks in a row',
      'Lifts and your body weight',
      'Weight lifted',
    ]);
    expect(
      find.text('Your heaviest lift, compared with what you weigh'),
      findsOneWidget,
    );
    expect(find.text('80 kg, yesterday'), findsOneWidget);
    expect(find.text('Add body weight'), findsNothing);
    await expectAccessibleTargets(tester);
  });

  testWidgets('All opens every medal of the kind', (tester) async {
    await _pump(tester, sampleStores());

    await tester.tap(find.bySemanticsLabel('All 4, Workouts'));
    await tester.pumpAndSettle();

    expect(find.byType(AllMedalsPage), findsOneWidget);
  });

  testWidgets('a tap opens a medal and the newest, Done closes', (
    tester,
  ) async {
    await _pump(tester, sampleStores());

    for (final label in [
      RegExp('^Newest medal, Your body weight'),
      RegExp('^3 weeks in a row, 20 Dec'),
    ]) {
      await tester.tap(find.bySemanticsLabel(label));
      await tester.pumpAndSettle();
      expect(find.byType(TurningMedal), findsOneWidget);
      await tester.tap(find.bySemanticsLabel('Done'));
      await tester.pumpAndSettle();
      expect(find.byType(TurningMedal), findsNothing);
    }
  });

  testWidgets('asks for a body weight that is too old and saves it', (
    tester,
  ) async {
    final stores = sampleStores();
    final data = (stores.history as SampleHistoryStore).data;
    data.bodyWeights.removeWhere(
      (entry) => entry.date.isAfter(DateTime(2026, 12, 1)),
    );
    await _pump(tester, stores);
    expect(find.text('Needs your weight'), findsOneWidget);

    await tester.tap(find.text('Add body weight'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(data.bodyWeights.last.date, DateTime(2026, 12, 22));
    expect(find.text('Needs your weight'), findsNothing);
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
