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

  testWidgets('the way back stands between minimise and Finish', (
    tester,
  ) async {
    final page = await Running.pump(tester);
    await page.tap('Incline dumbbell');

    final back = tester.getRect(
      find.bySemanticsLabel('Back to Overhead press, set 2 of 3'),
    );
    final minimise = tester.getRect(find.bySemanticsLabel('Minimise workout'));
    final finish = tester.getRect(find.bySemanticsLabel('Finish'));
    expect(back.left, minimise.right + 4);
    expect(back.right, finish.left - 8);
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
