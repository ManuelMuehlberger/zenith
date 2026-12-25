import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/plan.dart';
import 'package:zenith/features/plan/unsaved_changes.dart';

import '../../helpers/redesign_checks.dart';
import 'plan_harness.dart';

void main() {
  Future<OverlayState> overlayOf(WidgetTester tester) async {
    await pumpZ(tester, const SizedBox(key: Key('page')));
    return Navigator.of(tester.element(find.byKey(const Key('page')))).overlay!;
  }

  testWidgets('says that an unsaved new workout was added', (tester) async {
    final stores = sampleStores();
    final count = stores.plans.plans.length;
    final draft = stores.plans.draftPlan();
    stores.data.unsaved = WorkoutPlan(
      id: draft.id,
      name: 'Hotel',
      style: draft.style,
      color: draft.color,
    );

    await takeOverUnsaved(stores.plans, await overlayOf(tester));
    await tester.pumpAndSettle();

    expect(find.text('Hotel added'), findsOneWidget);
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(stores.plans.plans, hasLength(count));
    await endNotes(tester);
  });

  testWidgets('says nothing without changes', (tester) async {
    final stores = sampleStores();
    stores.data.unsaved = pushDayOf(stores);

    await takeOverUnsaved(stores.plans, await overlayOf(tester));
    await tester.pumpAndSettle();

    expect(find.text('Undo'), findsNothing);
    expect(stores.data.unsaved, isNull);
  });

  testWidgets('keeps what cannot be saved', (tester) async {
    final stores = sampleStores(SampleVariant.failing);
    stores.data.unsaved = WorkoutPlan(
      id: 'push-day',
      name: 'Changed',
      style: pushDayOf(stores).style,
      color: pushDayOf(stores).color,
    );

    await takeOverUnsaved(stores.plans, await overlayOf(tester));
    await tester.pumpAndSettle();

    expect(find.text("Couldn't save the workout"), findsOneWidget);
    expect(stores.data.unsaved, isNotNull);
    await endNotes(tester);
  });
}
