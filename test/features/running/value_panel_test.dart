import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/exercise.dart';
import 'package:zenith/features/running/value_panel.dart';
import 'package:zenith/ui/training.dart';

import '../../helpers/redesign_checks.dart';
import 'running_harness.dart';

ZWeightPicker _picker(WidgetTester tester) =>
    tester.widget(find.byType(ZWeightPicker));

Future<void> _open(WidgetTester tester, String field) async {
  await tester.tap(find.bySemanticsLabel(field));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('the weight sheet changes the set at once', (tester) async {
    final page = await Running.pump(tester);

    await _open(tester, 'Weight');
    expect(_picker(tester).equipment, Equipment.barbell);
    expect(_picker(tester).onLoadsPlates, isNull);
    await page.tap('More weight');
    expect(_picker(tester).kg, 42.5);
    await page.tap('Done');
    expect(find.byType(ValuePanel), findsNothing);
    await page.tap('Log set 2');

    expect(page.logged('Overhead press').last.kg, 42.5);
  });

  testWidgets('keeps the tapped plates until minus or plus', (tester) async {
    final page = await Running.pump(tester);
    final id = page.named('Overhead press').id;
    await _open(tester, 'Weight');

    _picker(tester).onPlates!([10]);
    await tester.pumpAndSettle();
    expect(_picker(tester).plates, [10]);
    await page.tap('Less weight');

    expect(page.stores.session.platesOf(id), isNull);
  });

  testWidgets('"Log set" works with the sheet open and closes it', (
    tester,
  ) async {
    final page = await Running.pump(tester);
    await _open(tester, 'Reps');

    await page.tap('Log set 2');

    expect(find.byType(ValuePanel), findsNothing);
    expect(page.logged('Overhead press'), hasLength(2));
  });

  testWidgets('a number of reps is picked with one tap', (tester) async {
    final page = await Running.pump(tester);

    await _open(tester, 'Reps');
    await expectAccessibleTargets(tester);
    await page.tap('12 reps');

    expect(find.byType(ValuePanel), findsNothing);
    await page.tap('Log set 2');
    expect(page.logged('Overhead press').last.reps, 12);
  });

  testWidgets('a tap beside the card closes it', (tester) async {
    await Running.pump(tester);
    await _open(tester, 'Weight');

    await tester.tapAt(const Offset(4, 110));
    await tester.pumpAndSettle();

    expect(find.byType(ValuePanel), findsNothing);
  });

  testWidgets('a machine can be said to take plates', (tester) async {
    final page = await Running.pump(
      tester,
      prepare: (stores) async {
        final machine = await stores.exercises.create(
          const OwnExerciseDraft(name: 'Press', equipment: Equipment.machine),
        );
        await stores.session.addExercise(machine);
      },
    );
    await page.tap('Press');
    await _open(tester, 'Weight');

    _picker(tester).onLoadsPlates!(true);
    await tester.pumpAndSettle();

    expect(_picker(tester).loadsPlates, isTrue);
  });

  testWidgets('opening the sheet in lb changes nothing', (tester) async {
    final page = await Running.pump(tester, prepare: useLb);

    await _open(tester, 'Weight');
    await page.tap('Done');
    await page.tap('Log set 2');

    expect(page.logged('Overhead press').last.kg, 40);
  });

  testWidgets('fits 200% text on a small phone', (tester) async {
    final page = await Running.pump(
      tester,
      size: const Size(360, 640),
      textScale: 2,
    );

    await _open(tester, 'Weight');
    expect(tester.takeException(), isNull);
    await page.tap('Done');
    await _open(tester, 'Reps');
    expect(tester.takeException(), isNull);
  });

  testWidgets('two taps of a plate stay two plates', (tester) async {
    final page = await Running.pump(tester);
    final id = page.named('Overhead press').id;
    await _open(tester, 'Weight');

    await page.tap('Add two 5 kg plates');
    await page.tap('Add two 5 kg plates');

    expect(_picker(tester).kg, 60);
    expect(page.stores.session.platesOf(id), [10, 5, 5]);
  });

  for (final name in [
    'Overhead press',
    'Calf raise',
    'Incline dumbbell',
    'Leg press',
    'Pull-up',
  ]) {
    testWidgets('$name leaves "Log set" in sight and "Done" in reach', (
      tester,
    ) async {
      final page = await Running.pump(
        tester,
        size: referenceSize,
        prepare: (stores) async {
          final info = catalogue(stores, name);
          final exercises = stores.session.current!.exercises;
          if (!exercises.any((e) => e.exercise.id == info.id)) {
            await stores.session.addExercise(info);
          }
        },
      );
      await page.stores.session.selectExercise(page.named(name).id);
      await tester.pumpAndSettle();
      await _open(tester, 'Weight');

      expect(tester.takeException(), isNull);
      expect(
        tester.getBottomLeft(find.textContaining('Log set')).dy,
        lessThanOrEqualTo(tester.getTopLeft(find.byType(ValuePanel)).dy),
      );
      expect(
        tester.getBottomLeft(find.text('Done')).dy,
        lessThanOrEqualTo(referenceSize.height),
      );
    });
  }
}
