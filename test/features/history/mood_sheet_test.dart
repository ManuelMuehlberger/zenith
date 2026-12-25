import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/features/history/mood_sheet.dart';
import 'package:zenith/features/history/past_workout_controller.dart';
import 'package:zenith/ui/mood_faces.dart';

import '../../helpers/redesign_checks.dart';
import 'history_harness.dart';

Future<PastWorkoutController> _open(
  WidgetTester tester,
  SampleStores stores,
  String id, {
  double textScale = 1,
  Size size = referenceSize,
}) async {
  final controller = controllerOf(stores, id);
  addTearDown(controller.dispose);
  await pumpOpener(
    tester,
    (context) => showMoodSheet(context, controller),
    textScale: textScale,
    size: size,
  );
  return controller;
}

void main() {
  testWidgets('saves a face at once and takes it back', (tester) async {
    final stores = sampleStores();
    final id = december(stores, 16).id;
    await _open(tester, stores, id);
    expect(find.byType(MoodFaces), findsOneWidget);

    await tap(tester, 'Great');
    expect(stored(stores, id).mood, 5);

    await tap(tester, 'Great');
    expect(stored(stores, id).mood, isNull);
  });

  testWidgets('offers undo after the sheet is closed', (tester) async {
    final stores = sampleStores();
    final id = december(stores, 16).id;
    final before = stored(stores, id);
    await _open(tester, stores, id);
    await tester.enterText(find.byType(TextField), 'Tired');
    await tester.pumpAndSettle();

    await tap(tester, 'Done');
    expect(find.text('${before.name} changed'), findsOneWidget);
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();

    expect(stored(stores, id).note, before.note);
    expect(stored(stores, id).mood, before.mood);
  });

  testWidgets('keeps the note when the sheet is left by back', (tester) async {
    final stores = sampleStores();
    final id = december(stores, 16).id;
    await _open(tester, stores, id);

    await tester.enterText(find.byType(TextField), 'Tired ');
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(stored(stores, id).note, 'Tired');
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(find.text('Tired'), findsOneWidget);
    await tap(tester, 'Done');
    expect(find.text('How was it?'), findsNothing);
  });

  testWidgets('has accessible targets and fits large text', (tester) async {
    final stores = sampleStores();
    await _open(tester, stores, december(stores, 16).id);
    await expectAccessibleTargets(tester);

    await _open(
      tester,
      stores,
      december(stores, 16).id,
      textScale: 2,
      size: const Size(360, 780),
    );

    expect(tester.takeException(), isNull);
  });
}
