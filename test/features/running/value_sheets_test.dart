import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/ui/controls.dart';

import '../../ui/training/parent.dart';
import 'running_harness.dart';

void main() {
  testWidgets('the typed time follows its ruler', (tester) async {
    final page = await Running.pump(
      tester,
      variant: SampleVariant.full,
      prepare: startWalk,
    );
    await page.tap('Time, type it in');

    await flickAndCatchRolling(tester);
    final between = int.parse(rollingText(tester));
    await page.tap('Save');

    expect(page.logged('Walk').single.seconds, greaterThan(between * 60));
  });

  testWidgets('a typed time has no level if the exercise logs none', (
    tester,
  ) async {
    final page = await Running.pump(
      tester,
      variant: SampleVariant.full,
      prepare: startWalk,
    );

    await page.tap('Time, type it in');
    await page.tap('Save');

    final done = page.logged('Walk').single;
    expect((done.seconds, done.level), (600, 0));
  });

  for (final other in [true, false]) {
    testWidgets('the time can be saved unless the clock of another exercise '
        'runs: ${other ? 'another' : 'its own'}', (tester) async {
      final page = await Running.pump(
        tester,
        variant: SampleVariant.full,
        prepare: (stores) async {
          await startWalk(stores);
          await stores.session.addExercise(catalogue(stores, 'Rowing machine'));
        },
      );
      final clocked = other ? 'Rowing machine' : 'Walk';
      await page.stores.session.startCardio(page.named(clocked).id);
      await page.stores.session.selectExercise(page.named('Walk').id);
      await tester.pumpAndSettle(const Duration(milliseconds: 100));
      await page.pass(const Duration(minutes: 2));

      await page.tap('Time, type it in');

      final save = find.widgetWithText(ZButton, 'Save');
      expect(tester.widget<ZButton>(save).onPressed == null, other);
      await tester.tap(save, warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(page.logged('Walk'), hasLength(other ? 0 : 1));
    });
  }
}
