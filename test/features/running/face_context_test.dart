import 'package:flutter_test/flutter_test.dart';

import 'running_harness.dart';

void main() {
  testWidgets('a finished exercise shows the fields of its last set', (
    tester,
  ) async {
    final page = await Running.pump(tester);

    await page.tap('Bench press');

    expect(find.text('Save set 4'), findsOneWidget);
  });
}
