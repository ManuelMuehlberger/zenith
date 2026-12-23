import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/ui/training.dart';

import '../../helpers/redesign_checks.dart';
import '../../ui/training/parent.dart';
import 'running_harness.dart';

void main() {
  testWidgets('the weight sheet changes the set at once', (tester) async {
    final page = await Running.pump(tester);

    await page.tap('Set weight');
    expect(find.byType(BarbellPicker), findsOneWidget);
    await page.tap('Heavier');
    await page.tap('Add two 10 kg plates');
    await page.tap('Lighter');
    await page.tap('Done');
    await page.tap('Log set 2');

    expect(page.logged('Overhead press').last.kg, 60);
  });

  testWidgets('without a barbell there is a ruler', (tester) async {
    final page = await Running.pump(tester);
    await page.tap('Lateral raise');

    await page.tap('Set weight');

    expect(find.byType(BarbellPicker), findsNothing);
    expect(find.byType(ZRuler), findsOneWidget);
    // Dumbbells go in steps of 2 from 10 kg on.
    await page.tap('Heavier');
    await page.tap('Done');
    await page.tap('Log set 1');
    expect(page.logged('Lateral raise').single.kg, 12);
  });

  testWidgets('the weight follows the ruler, Done takes where it stops', (
    tester,
  ) async {
    final page = await Running.pump(tester);
    await page.tap('Lateral raise');
    await page.tap('Set weight');

    await flickAndCatchRolling(tester);
    final between = double.parse(rollingText(tester));
    await page.tap('Done');
    await page.tap('Log set 1');

    expect(page.logged('Lateral raise').single.kg, greaterThan(between));
  });

  testWidgets('the typed time follows its ruler', (tester) async {
    final page = await Running.pump(
      tester,
      variant: SampleVariant.full,
      prepare: startWalk,
    );
    await page.tap('Time 0:00, type it in');

    await flickAndCatchRolling(tester);
    final between = int.parse(rollingText(tester));
    await page.tap('Save');

    expect(page.logged('Walk').single.seconds, greaterThan(between * 60));
  });

  testWidgets('the weight sheet works in pounds', (tester) async {
    final page = await Running.pump(tester, prepare: useLb);

    await page.tap('Set weight');
    await page.tap('Add two 25 lb plates');
    await page.tap('Done');

    await page.tap('Log set 2');

    // 88 lb is written, 85 is on the bar, and two 25 lb plates make 135.
    expect(
      page.logged('Overhead press').last.kg,
      closeTo(135 * 0.45359237, 1e-9),
    );
  });

  testWidgets('opening the weight sheets in lb changes nothing', (
    tester,
  ) async {
    final page = await Running.pump(tester, prepare: useLb);

    await page.tap('Set weight');
    await page.tap('Done');
    await page.tap('Log set 2');
    expect(page.logged('Overhead press').last.kg, 40);

    await page.tap('Lateral raise');
    await page.tap('Set weight');
    await page.tap('Done');
    await page.tap('Log set 1');
    expect(page.logged('Lateral raise').single.kg, 10);
  });

  testWidgets('a number of reps is picked with one tap', (tester) async {
    final page = await Running.pump(tester);

    await page.tap('Set reps');
    await expectAccessibleTargets(tester);
    await page.tap('12 reps');

    expect(find.text('Reps'), findsOneWidget);
    await page.tap('Log set 2');
    expect(page.logged('Overhead press').last.reps, 12);
  });

  testWidgets('a typed time has no level if the exercise logs none', (
    tester,
  ) async {
    final page = await Running.pump(
      tester,
      variant: SampleVariant.full,
      prepare: startWalk,
    );

    await page.tap('Time 0:00, type it in');
    await page.tap('Save');

    final done = page.logged('Walk').single;
    expect((done.seconds, done.level), (600, 0));
  });

  testWidgets('the sheets fit 200% text on a small phone', (tester) async {
    final page = await Running.pump(
      tester,
      size: const Size(360, 640),
      textScale: 2,
    );

    await page.tap('Set weight');
    expect(tester.takeException(), isNull);
    await page.tap('Done');
    await page.tap('Set reps');
    expect(tester.takeException(), isNull);
  });
}
