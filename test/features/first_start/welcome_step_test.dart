import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/features/first_start/welcome_art.dart';
import 'package:zenith/features/first_start/welcome_step.dart';

import '../../helpers/redesign_checks.dart';

void main() {
  testWidgets('starts or restores', (tester) async {
    final taps = <String>[];
    await pumpZ(
      tester,
      WelcomeStep(
        onStart: () => taps.add('start'),
        onRestore: () => taps.add('restore'),
      ),
      stores: SampleStores(),
    );

    await tester.tap(find.bySemanticsLabel('Get started'));
    await tester.tap(find.bySemanticsLabel('Restore a backup'));

    expect(taps, ['start', 'restore']);
    expect(tester.getSize(find.byType(WelcomeArt)).height, closeTo(488, 0.5));
    await expectAccessibleTargets(tester);
  });

  testWidgets('fits large text and stands still', (tester) async {
    final step = WelcomeStep(onStart: () {}, onRestore: () {});
    await expectFitsLargeText(tester, step, stores: SampleStores());
    await expectStillWhenCalm(tester, step, stores: SampleStores());
  });
}
