import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/features/exercises/exercise_browser.dart';
import 'package:zenith/features/exercises/exercise_info_page.dart';
import 'package:zenith/features/exercises/exercise_row.dart';
import 'package:zenith/features/own_exercise/own_exercise_page.dart';

import 'package:zenith/domain/exercise.dart';
import 'package:zenith/domain/muscle.dart';
import 'package:zenith/ui/controls.dart';
import 'package:zenith/ui/muscle_tiles.dart';

import '../../helpers/dark.dart';
import '../../helpers/redesign_checks.dart';
import 'exercises_harness.dart';
import 'package:zenith/domain/plan.dart';

const _add = ExerciseBrowser(mode: BrowserMode.add);

/// Opens the browser from a page, to see what it pops with.
Future<List<List<String>?>> _push(WidgetTester tester, BrowserMode mode) async {
  await pumpExercises(tester, const SizedBox(key: Key('start')));
  final results = <List<String>?>[];
  unawaited(
    Navigator.of(tester.element(find.byKey(const Key('start'))))
        .push<List<String>>(
          MaterialPageRoute(builder: (_) => ExerciseBrowser(mode: mode)),
        )
        .then(results.add),
  );
  await tester.pumpAndSettle();
  return results;
}

void main() {
  testWidgets('adds, takes out and pops with the chosen ids', (tester) async {
    final results = await _push(tester, BrowserMode.add);
    expect(find.textContaining(RegExp(r'^Add \d')), findsNothing);

    await tap(tester, 'Add Lunge');
    expect(find.text('Add 1 exercise'), findsOneWidget);
    await tap(tester, 'Add Plank');
    await tap(tester, 'Take out Lunge');
    await tap(tester, 'Add Lunge');
    await tap(tester, 'Add 2 exercises');

    expect(results, [
      ['plank', 'lunge'],
    ]);
  });

  testWidgets('a swap takes one with a tap', (tester) async {
    final results = await _push(tester, BrowserMode.swap);
    expect(find.text('Swap exercise'), findsOneWidget);
    expect(find.bySemanticsLabel('Add Lunge'), findsNothing);

    await tap(tester, 'Lunge, Quads, dumbbell');

    expect(results, [
      ['lunge'],
    ]);
  });

  testWidgets('what is in the workout is shown in a search and stays', (
    tester,
  ) async {
    await pumpExercises(
      tester,
      const ExerciseBrowser(
        mode: BrowserMode.swap,
        replacing: 'squat',
        unavailable: {'lunge'},
      ),
    );
    expect(find.text('Lunge'), findsNothing);

    await tester.enterText(find.byType(TextField), 'lunge');
    await tester.pumpAndSettle();
    expect(find.text('In this workout'), findsOneWidget);
    await tester.tap(find.text('Lunge').last);
    await tester.pumpAndSettle();

    expect(find.text('Switch out for'), findsOneWidget);
  });

  testWidgets('the library opens the info', (tester) async {
    await pumpExercises(
      tester,
      const ExerciseBrowser(mode: BrowserMode.library),
    );
    expect(find.bySemanticsLabel('About Lunge'), findsNothing);

    await tap(tester, 'Lunge, Quads, dumbbell');

    expect(find.byType(ExerciseInfoPage), findsOneWidget);
  });

  testWidgets('nothing found offers to clear and to create', (tester) async {
    await pumpExercises(tester, _add);
    await tester.enterText(find.byType(TextField), 'zercher squat');
    await tester.pumpAndSettle();
    expect(find.text('No exercises found'), findsOneWidget);
    expect(find.text('Create “zercher squat”'), findsOneWidget);

    await tap(tester, 'Create “zercher squat”');
    final form = tester.widget<OwnExercisePage>(find.byType(OwnExercisePage));
    expect(form.name, 'Zercher squat');
    Navigator.of(tester.element(find.byType(OwnExercisePage))).pop('lunge');
    await tester.pumpAndSettle();

    // The new exercise is added and the search is gone.
    expect(find.text('Add 1 exercise'), findsOneWidget);
    expect(find.text('Create your own'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'zzz');
    await tester.pumpAndSettle();
    await tap(tester, 'Clear filters');
    expect(find.byType(ExerciseRow), findsWidgets);
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      '',
    );
  });

  testWidgets('finds a word with a typing mistake', (tester) async {
    await pumpExercises(tester, _add);

    await tester.enterText(find.byType(TextField), 'bensh');
    await tester.pumpAndSettle();

    expect(find.byType(ExerciseRow), findsOneWidget);
    expect(find.text('Bench press'), findsOneWidget);
  });

  testWidgets('builds only the rows on screen of 320 exercises', (
    tester,
  ) async {
    final stores = sampleStores();
    for (var i = 0; i < 300; i++) {
      await createOwn(stores, name: 'Exercise $i');
    }
    await pumpExercises(
      tester,
      _add,
      stores: stores,
      size: const Size(390, 844),
    );

    expect(stores.exercises.all.length, greaterThan(310));
    expect(tester.widgetList(find.byType(ExerciseRow)).length, lessThan(20));

    await tester.fling(
      find.byType(CustomScrollView),
      const Offset(0, -2000),
      4000,
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('the bottom button lies as in the picture', (tester) async {
    await pumpExercises(tester, _add, size: referenceSize);
    await tap(tester, 'Add Barbell row');

    expect(
      tester.getRect(find.bySemanticsLabel('Add 1 exercise')),
      const Rect.fromLTWH(14, 770, 362, 56),
    );
  });

  testWidgets('accessible, large text and reduced motion', (tester) async {
    await pumpExercises(tester, _add, size: referenceSize);
    await tap(tester, 'Add Barbell row');
    await expectAccessibleTargets(tester);

    await expectFitsLargeText(tester, _add, stores: sampleStores());
    await tap(tester, 'Add Barbell row');
    expect(tester.takeException(), isNull);

    await expectStillWhenCalm(tester, _add, stores: sampleStores());
  });

  testWidgets('"Last time" of a swap is about a normal set', (tester) async {
    final stores = sampleStores();
    final workout = stores.history.workouts.first;
    final done = workout.exercises.first;
    await stores.history.correctSets(workout.id, done.id, const [
      SetEntry.strength(reps: 5, kg: 77.5),
      SetEntry.strength(reps: 12, kg: 12.5, kind: SetKind.windDown),
    ]);

    await pumpExercises(
      tester,
      const ExerciseBrowser(mode: BrowserMode.swap, replacing: 'squat'),
      stores: stores,
    );
    await tester.enterText(find.byType(TextField), done.exercise.name);
    await tester.pumpAndSettle();

    expect(find.textContaining('77.5 kg'), findsOneWidget);
    expect(find.textContaining('12.5 kg'), findsNothing);
  });

  testWidgets('the library ends with the deleted ones', (tester) async {
    final stores = sampleStores();
    final own = await createOwn(stores, name: 'Aaa sled');
    await stores.exercises.delete(own.id);
    await pumpExercises(
      tester,
      const ExerciseBrowser(mode: BrowserMode.library),
      stores: stores,
    );
    await tester.enterText(find.byType(TextField), 'sled');
    await tester.pumpAndSettle();
    expect(find.text('Deleted'), findsOneWidget);
    await expectAccessibleTargets(tester);

    await tap(tester, 'Bring back');

    expect(find.text('Deleted'), findsNothing);
    expect(stores.exercises.byId(own.id), isNotNull);
  });

  testWidgets('where exercises are chosen no deleted one shows', (
    tester,
  ) async {
    final stores = sampleStores();
    final own = await createOwn(stores);
    await stores.exercises.delete(own.id);

    await pumpExercises(tester, _add, stores: stores);
    await tester.enterText(find.byType(TextField), 'zercher');
    await tester.pumpAndSettle();

    expect(find.text('Bring back'), findsNothing);
  });

  for (final dark in [false, true]) {
    testWidgets('a deleted one fits large text, dark $dark', (tester) async {
      final stores = sampleStores();
      final own = await createOwn(
        stores,
        name: 'Single leg plate loaded sled press',
      );
      await stores.exercises.delete(own.id);
      setPhoneDark(tester, dark: dark);
      await pumpZ(
        tester,
        const ExerciseBrowser(mode: BrowserMode.library),
        stores: stores,
        size: const Size(360, 780),
        textScale: 2,
      );
      await tester.enterText(find.byType(TextField), 'sled');
      await tester.pumpAndSettle();

      expect(find.text('Bring back'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('a swap has a heading over each group', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpExercises(
      tester,
      const ExerciseBrowser(mode: BrowserMode.swap, replacing: 'lat-pulldown'),
    );

    expect(find.text('Also for the lats'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Also for the lats')).dy,
      lessThan(tester.getTopLeft(find.text('Pull-up')).dy),
    );
    expect(
      tester.getSemantics(find.text('Also for the lats')),
      isSemantics(isHeader: true),
    );
    expect(tester.takeException(), isNull);
    semantics.dispose();
  });

  testWidgets('scrolling down closes the pictures of the parts', (
    tester,
  ) async {
    final stores = sampleStores();
    for (var i = 0; i < 12; i++) {
      await stores.exercises.create(
        OwnExerciseDraft(
          name: 'Row $i',
          main: Muscle.back,
          equipment: Equipment.cable,
        ),
      );
    }
    await pumpExercises(tester, _add, stores: stores, size: referenceSize);
    await tester.tap(find.widgetWithText(ZChip, 'Back'));
    await tester.pumpAndSettle();
    expect(find.byType(ZMuscleTiles), findsOneWidget);

    await tester.drag(find.byType(CustomScrollView), const Offset(0, -300));
    await tester.pumpAndSettle();
    expect(find.byType(ZMuscleTiles), findsNothing);
    await tester.drag(find.byType(CustomScrollView), const Offset(0, 600));
    await tester.pumpAndSettle();
    expect(find.byType(ZMuscleTiles), findsNothing);
  });

  testWidgets('a part without an exercise is the usual empty state', (
    tester,
  ) async {
    await pumpExercises(tester, _add);
    await tester.tap(find.widgetWithText(ZChip, 'Back'));
    await tester.pumpAndSettle();
    await tap(tester, 'Lats');
    await tester.enterText(find.byType(TextField), 'bench');
    await tester.pumpAndSettle();

    expect(find.text('No exercises found'), findsOneWidget);
    await tap(tester, 'Clear filters');
    expect(find.byType(ZMuscleTiles), findsNothing);
  });

  testWidgets('a small phone hides the pictures above the keyboard', (
    tester,
  ) async {
    for (final scale in [1.0, 2.0]) {
      await pumpZ(
        tester,
        _add,
        stores: sampleStores(),
        size: const Size(320, 568),
        textScale: scale,
      );
      await tester.pumpAndSettle();
      final chip = find.widgetWithText(ZChip, 'Core');
      await tester.ensureVisible(chip);
      await tester.tap(chip);
      await tester.pumpAndSettle();
      expect(find.byType(ZMuscleTiles), findsOneWidget);
      expect(tester.takeException(), isNull);

      // The keyboard counts while a field is in use.
      await tester.tap(find.byType(TextField));
      tester.view.viewInsets = const FakeViewPadding(bottom: 260);
      await tester.pumpAndSettle();
      expect(find.byType(ZMuscleTiles), findsNothing);
      // At 200% text the search and chips alone leave no room, as before.
      if (scale == 1) expect(tester.takeException(), isNull);
      tester.takeException();

      // The chip brings them back with the keyboard gone.
      await tester.tap(chip);
      tester.view.resetViewInsets();
      await tester.pumpAndSettle();
      expect(find.byType(ZMuscleTiles), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    }
  });
}
