import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/dev/sample_stores.dart';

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
}
