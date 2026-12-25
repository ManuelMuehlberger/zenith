import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/domain/later_writer.dart';
import 'package:zenith/features/own_exercise/muscle_picker.dart';
import 'package:zenith/features/own_exercise/own_exercise_page.dart';
import 'package:zenith/theme/zenith_tokens.dart';

import '../../helpers/redesign_checks.dart';
import 'own_exercise_harness.dart';

/// Opens the form from a page and collects what it pops with.
Future<List<String?>> _open(
  WidgetTester tester,
  SampleStores stores, {
  OwnExercisePage page = const OwnExercisePage(name: 'Zercher squat'),
}) async {
  await pumpZ(
    tester,
    const SizedBox(key: Key('start')),
    stores: stores,
    size: const Size(390, 1500),
  );
  final results = <String?>[];
  unawaited(
    Navigator.of(
      tester.element(find.byKey(const Key('start'))),
    ).push<String>(MaterialPageRoute(builder: (_) => page)).then(results.add),
  );
  await tester.pumpAndSettle();
  return results;
}

void main() {
  testWidgets('the button names what is missing and saves', (tester) async {
    final stores = sampleStores();
    final results = await _open(tester, stores, page: const OwnExercisePage());

    expect(find.text('Give it a name'), findsOneWidget);
    await type(tester, 'Lunge');
    expect(find.text('This name is taken'), findsOneWidget);
    await type(tester, 'Zercher squat');
    expect(find.text('Choose a main muscle'), findsOneWidget);
    await tapMuscle(tester, 'Quads');
    expect(find.text('Choose the equipment'), findsOneWidget);
    await tapMuscle(tester, 'Glutes');
    await tap(tester, 'Barbell');
    await tap(tester, 'Save exercise');

    final saved = stores.exercises.byId(results.single!)!;
    expect(saved.name, 'Zercher squat');
    expect(saved.main!.label, 'Quads');
    expect(saved.helpers.single.label, 'Glutes');
    expect(saved.isOwn, isTrue);
  });

  testWidgets('cardio hides the figure', (tester) async {
    await pumpForm(tester);
    expect(find.byType(MusclePicker), findsOneWidget);

    await tap(tester, 'Cardio');

    expect(find.byType(MusclePicker), findsNothing);
    expect(find.text('Barbell'), findsNothing);
    expect(find.text('Machine'), findsOneWidget);
    expect(find.text('None'), findsOneWidget);
  });

  testWidgets('a picture is added and removed', (tester) async {
    await pumpForm(
      tester,
      page: OwnExercisePage(pickImage: () async => '/nowhere.jpg'),
    );

    await tap(tester, 'Add a picture');
    expect(find.text('Picture'), findsOneWidget);
    await tap(tester, 'Remove');
    expect(find.text('Add a picture'), findsOneWidget);
  });

  testWidgets('cancelling adds nothing and says nothing', (tester) async {
    await pumpForm(tester, page: OwnExercisePage(pickImage: () async => null));

    await tap(tester, 'Add a picture');

    expect(find.text('Add a picture'), findsOneWidget);
    expect(find.text("Couldn't add the picture"), findsNothing);
  });

  testWidgets('a failing library and store show notes', (tester) async {
    await pumpForm(
      tester,
      stores: sampleStores(SampleVariant.failing),
      page: OwnExercisePage(
        name: 'Zercher squat',
        pickImage: () => Future.error(StateError('denied')),
      ),
    );

    await tap(tester, 'Add a picture');
    expect(find.text("Couldn't add the picture"), findsOneWidget);
    await tap(tester, 'Cardio');
    await tap(tester, 'Save exercise');
    expect(find.text("Couldn't save the exercise"), findsOneWidget);
    expect(find.byType(OwnExercisePage), findsOneWidget);
    await tester.pump(const Duration(seconds: 4));
  });

  testWidgets('edits an existing exercise', (tester) async {
    final stores = sampleStores();
    await pumpForm(
      tester,
      stores: stores,
      page: const OwnExercisePage(editId: 'lunge'),
    );

    expect(find.text('Edit exercise'), findsOneWidget);
    expect(find.text('Lunge'), findsOneWidget);
    expect(find.textContaining('Save'), findsNothing);
  });

  testWidgets('stores a change at once and offers undo after leaving', (
    tester,
  ) async {
    final stores = sampleStores();
    await _open(tester, stores, page: const OwnExercisePage(editId: 'lunge'));
    await type(tester, 'Deep lunge');
    await tester.pump(LaterWriter.pause);
    expect(stores.exercises.byId('lunge')!.name, 'Deep lunge');

    await tap(tester, 'Back');

    expect(find.byType(OwnExercisePage), findsNothing);
    expect(find.text('Deep lunge changed'), findsOneWidget);
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(stores.exercises.byId('lunge')!.name, 'Lunge');
  });

  testWidgets('says what is missing while a change cannot be stored', (
    tester,
  ) async {
    final stores = sampleStores();
    await _open(tester, stores, page: const OwnExercisePage(editId: 'lunge'));

    await type(tester, '');
    expect(find.text('Give it a name'), findsOneWidget);
    await tap(tester, 'Back');

    expect(stores.exercises.byId('lunge')!.name, 'Lunge');
    expect(find.text('Undo'), findsNothing);
  });

  testWidgets('the background and a field left store what waits', (
    tester,
  ) async {
    final stores = sampleStores();
    await _open(tester, stores, page: const OwnExercisePage(editId: 'lunge'));
    await tester.enterText(find.byType(TextField).first, 'Deep lunge');
    await tester.pump();
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pump();
    await tester.pump();
    expect(stores.exercises.byId('lunge')!.name, 'Deep lunge');

    await tester.enterText(find.byType(TextField).first, 'Slow lunge');
    await tester.pump();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await tester.pump();
    expect(stores.exercises.byId('lunge')!.name, 'Slow lunge');
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
  });

  testWidgets('lies as in the picture', (tester) async {
    await pumpForm(tester, size: referenceSize);

    Rect card(String text) => tester.getRect(
      find
          .ancestor(of: find.text(text), matching: find.byType(Container))
          .first,
    );
    expect(card('Strength').height, closeTo(44, 1));
    expect(
      tester.getRect(find.bySemanticsLabel('Give it a name')),
      const Rect.fromLTWH(14, 770, 362, ZSize.button),
    );
  });

  testWidgets('stands still with reduced motion', (tester) async {
    await expectStillWhenCalm(
      tester,
      const OwnExercisePage(name: 'Zercher squat'),
      stores: sampleStores(),
    );
  });

  testWidgets('accessible and large text', (tester) async {
    const page = OwnExercisePage(name: 'Zercher squat');
    await pumpForm(tester, page: page);
    await expectAccessibleTargets(tester);

    await expectFitsLargeText(tester, page, stores: sampleStores());
    await tester.scrollUntilVisible(
      find.text('Notes'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(tester.takeException(), isNull);
  });
}
