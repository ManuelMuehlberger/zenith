import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/features/plan/plan_page.dart';
import 'package:zenith/ui/controls.dart';

import '../../helpers/redesign_checks.dart';
import 'plan_harness.dart';

const _menu = 'Cover, folder and more';

void main() {
  testWidgets('leads to the cover sheet', (tester) async {
    await pumpPlan(tester);
    await tap(tester, _menu);

    await tester.tap(find.text('Cover'));
    await tester.pumpAndSettle();

    expect(find.text('Horizon'), findsOneWidget);
    expect(find.text('Delete workout'), findsNothing);
  });

  testWidgets('moves into a new folder and out again', (tester) async {
    final stores = await pumpPlan(tester);
    await tap(tester, _menu);
    await tester.tap(find.text('Folder'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('New folder'));
    await tester.pumpAndSettle();

    await tap(tester, 'Save');
    expect(find.text('New folder'), findsOneWidget);
    expect(tester.widget<ZTextField>(find.byType(ZTextField)).bold, isTrue);
    await tester.enterText(find.byType(TextField).last, 'Gym');
    await tester.pumpAndSettle();
    await tap(tester, 'Save');

    final folder = stores.plans.folders.firstWhere((f) => f.name == 'Gym');
    expect(pushDayOf(stores).folderId, folder.id);

    await tap(tester, _menu);
    expect(find.text('Gym'), findsOneWidget);
    await tester.tap(find.text('Folder'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('No folder'));
    await tester.pumpAndSettle();

    expect(pushDayOf(stores).folderId, isNull);
  });

  testWidgets('a folder that cannot be saved keeps the sheet', (tester) async {
    final stores = sampleStores(SampleVariant.failing);
    await pumpPlan(tester, stores: stores);
    await tap(tester, _menu);
    await tester.tap(find.text('Folder'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('New folder'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'Gym');
    await tester.pumpAndSettle();

    await tap(tester, 'Save');

    expect(find.text("Couldn't save the folder"), findsOneWidget);
    expect(find.text('Gym'), findsOneWidget);
    await endNotes(tester);
  });

  testWidgets('a new workout has nothing to duplicate', (tester) async {
    await pumpPlan(tester, page: const PlanPage());
    await tap(tester, _menu);

    expect(find.text('Duplicate'), findsNothing);
    expect(find.text('None'), findsOneWidget);
  });

  testWidgets('targets, labels and reduced motion', (tester) async {
    await pumpPlan(tester, calm: true);
    await tap(tester, _menu);

    expect(tester.hasRunningAnimations, isFalse);
    await expectAccessibleTargets(tester);
    await tester.tap(find.text('Folder'));
    await tester.pumpAndSettle();
    await expectAccessibleTargets(tester);
  });

  testWidgets('fits large text', (tester) async {
    await pumpPlan(tester, size: const Size(360, 780), textScale: 2);
    await tap(tester, _menu);

    expect(tester.takeException(), isNull);
  });
}
