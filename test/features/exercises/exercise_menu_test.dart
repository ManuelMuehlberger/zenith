import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/app/routes.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/domain/plan.dart';
import 'package:zenith/features/exercises/exercise_info_page.dart';
import 'package:zenith/features/own_exercise/own_exercise_page.dart';

import '../../helpers/dark.dart';
import '../../helpers/redesign_checks.dart';
import 'exercises_harness.dart';

/// Puts [id] at the end of the first [count] workouts.
Future<void> _planIn(SampleStores stores, String id, int count) async {
  for (final plan in stores.plans.plans.take(count).toList()) {
    await stores.plans.savePlan(
      WorkoutPlan(
        id: plan.id,
        name: plan.name,
        style: plan.style,
        color: plan.color,
        exercises: [
          ...plan.exercises,
          stores.plans.plannedFor(stores.exercises.byId(id)!),
        ],
      ),
    );
  }
}

Future<String> _openMenu(
  WidgetTester tester,
  SampleStores stores, {
  int plans = 0,
  Size size = const Size(390, 1900),
  double textScale = 1,
}) async {
  final own = await createOwn(stores);
  await _planIn(stores, own.id, plans);
  await pumpZ(
    tester,
    const SizedBox(key: Key('start')),
    stores: stores,
    size: size,
    textScale: textScale,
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

  testWidgets('delete asks, then leaves the page and can be undone', (
    tester,
  ) async {
    final stores = sampleStores();
    final id = await _openMenu(tester, stores, plans: 2);
    final names = [for (final p in stores.plans.plans.take(2)) p.name];

    await tap(tester, 'Delete exercise');
    expect(find.text('Delete Zercher squat?'), findsOneWidget);
    expect(
      find.text('It leaves your list and these two workouts:'),
      findsOneWidget,
    );
    for (final name in names) {
      expect(find.text(name), findsOneWidget);
    }
    expect(stores.exercises.byId(id), isNotNull);
    await expectAccessibleTargets(tester);

    await tap(tester, 'Delete');

    expect(find.byType(ExerciseInfoPage), findsNothing);
    expect(find.text('Zercher squat deleted'), findsOneWidget);
    expect(stores.exercises.byId(id), isNull);

    await tap(tester, 'Undo');
    expect(stores.exercises.byId(id), isNotNull);
    await expireNotes(tester);
  });

  testWidgets('in no workout it names none, and Cancel keeps it', (
    tester,
  ) async {
    final stores = sampleStores();
    final id = await _openMenu(tester, stores);

    await tap(tester, 'Delete exercise');
    expect(find.textContaining('It leaves your list'), findsNothing);
    expect(
      find.text('You can bring it back from the end of the list of exercises.'),
      findsOneWidget,
    );
    await tap(tester, 'Cancel');

    expect(find.byType(ExerciseInfoPage), findsOneWidget);
    expect(stores.exercises.byId(id), isNotNull);
  });

  for (final dark in [false, true]) {
    testWidgets('the question fits large text, dark $dark', (tester) async {
      final stores = sampleStores();
      setPhoneDark(tester, dark: dark);
      await _openMenu(
        tester,
        stores,
        plans: 3,
        size: const Size(360, 780),
        textScale: 2,
      );

      await tap(tester, 'Delete exercise');

      expect(
        find.text('It leaves your list and these three workouts:'),
        findsOneWidget,
      );
      expect(find.text('Delete'), findsOneWidget);
      expect(find.text('Cancel'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
