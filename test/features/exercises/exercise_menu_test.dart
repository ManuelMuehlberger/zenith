import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/app/routes.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/features/exercises/exercise_info_page.dart';
import 'package:zenith/features/own_exercise/own_exercise_page.dart';

import '../../helpers/redesign_checks.dart';
import 'exercises_harness.dart';

Future<String> _openMenu(WidgetTester tester, SampleStores stores) async {
  final own = await createOwn(stores);
  await pumpExercises(
    tester,
    const SizedBox(key: Key('start')),
    stores: stores,
  );
  unawaited(
    Routes.exerciseInfo(tester.element(find.byKey(const Key('start'))), own.id),
  );
  await tester.pumpAndSettle();
  await tap(tester, 'More options');
  return own.id;
}

void main() {
  testWidgets('edit opens the form for this exercise', (tester) async {
    final id = await _openMenu(tester, sampleStores());
    await expectAccessibleTargets(tester);

    await tap(tester, 'Edit exercise');

    final form = tester.widget<OwnExercisePage>(find.byType(OwnExercisePage));
    expect(form.editId, id);
  });

  testWidgets('delete leaves the page and can be undone', (tester) async {
    final stores = sampleStores();
    final id = await _openMenu(tester, stores);

    await tap(tester, 'Delete exercise');

    expect(find.byType(ExerciseInfoPage), findsNothing);
    expect(find.text('Zercher squat deleted'), findsOneWidget);
    expect(stores.exercises.byId(id), isNull);

    await tap(tester, 'Undo');
    expect(stores.exercises.byId(id), isNotNull);
    await expireNotes(tester);
  });
}
