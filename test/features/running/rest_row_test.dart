import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/features/running/running_header.dart';

import 'running_harness.dart';

void main() {
  testWidgets('counts down, says Go and disappears', (tester) async {
    final page = await Running.pump(tester);
    expect(find.text('1:12'), findsOneWidget);
    final header = tester.widget(find.byType(RunningHeader));

    await page.pass(const Duration(seconds: 1));
    expect(find.text('1:11'), findsOneWidget);
    // The ticks do not rebuild the page.
    expect(tester.widget(find.byType(RunningHeader)), same(header));

    await page.pass(const Duration(seconds: 71));
    expect(find.text('Go'), findsOneWidget);

    await page.pass(const Duration(seconds: 11));
    expect(find.text('Go'), findsNothing);
    expect(find.text('Skip'), findsNothing);
  });

  testWidgets('takes 30 seconds more, or is skipped', (tester) async {
    final page = await Running.pump(tester);

    await page.tap('+30 s');
    expect(find.text('1:42'), findsOneWidget);

    await page.tap('Skip');
    expect(find.text('1:42'), findsNothing);
    expect(page.stores.session.rest, isNull);
  });

  testWidgets('ends under an open sheet', (tester) async {
    final page = await Running.pump(tester);
    await page.tap('Set weight');

    await page.pass(const Duration(seconds: 90));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Weight'), findsOneWidget);
    await page.tap('Done');
    expect(find.text('Skip'), findsNothing);
    expect(find.text('Log set 2'), findsOneWidget);
  });
}
