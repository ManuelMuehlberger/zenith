import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/dev/debug_page.dart';
import 'package:zenith/dev/sample_stores.dart';

import '../helpers/redesign_checks.dart';

void main() {
  testWidgets('offers every variant and reports the chosen one', (
    tester,
  ) async {
    SampleVariant? chosen;
    await pumpZ(
      tester,
      DebugPage(
        variant: SampleVariant.full,
        onVariant: (variant) => chosen = variant,
      ),
      stores: SampleStores(),
    );

    for (final variant in SampleVariant.values) {
      expect(find.text(variant.name), findsOneWidget);
    }
    await tester.tap(find.text('empty'));

    expect(chosen, SampleVariant.empty);
  });
}
