import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/ui/training.dart';

import '../../helpers/redesign_checks.dart';

void main() {
  Widget grid({int chosen = 8, ValueChanged<int>? onPick}) => ZNumberGrid(
    count: 50,
    chosen: chosen,
    noun: 'rep',
    onPick: onPick ?? (_) {},
  );

  testWidgets('a tap picks a number, the chosen one is marked', (tester) async {
    final semantics = tester.ensureSemantics();
    int? picked;
    await pumpZ(tester, grid(onPick: (n) => picked = n));

    expect(
      tester.getSemantics(find.bySemanticsLabel('8 reps')),
      isSemantics(isSelected: true),
    );
    await tester.tap(find.bySemanticsLabel('12 reps'));
    expect(picked, 12);
    await expectAccessibleTargets(tester);
    semantics.dispose();
  });

  testWidgets('a later number opens in sight', (tester) async {
    await pumpZ(tester, grid(chosen: 40));

    expect(find.text('40').hitTestable(), findsOneWidget);
  });

  testWidgets('fits 200% text on a narrow phone', (tester) async {
    await expectFitsLargeText(tester, grid());
  });
}
