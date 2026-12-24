import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/features/running/running_header.dart';

import 'running_harness.dart';

void main() {
  testWidgets('counts the time of the workout', (tester) async {
    final page = await Running.pump(tester);
    expect(find.text('18:44'), findsOneWidget);

    await page.pass(const Duration(seconds: 1));

    expect(find.text('18:45'), findsOneWidget);
    expect(find.byType(RunningHeader), findsOneWidget);
  });

  testWidgets('"Finish" asks what to do', (tester) async {
    final page = await Running.pump(tester);

    await page.tap('Finish');

    expect(find.text('8 sets left'), findsOneWidget);
  });

  testWidgets('minimise leaves the page and keeps the workout', (tester) async {
    final page = await Running.pump(tester);

    await page.tap('Minimise workout');

    expect(page.stores.session.current, isNotNull);
  });
}
