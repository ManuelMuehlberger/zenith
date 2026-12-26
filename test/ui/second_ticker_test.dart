import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/ui/second_ticker.dart';

import '../features/running/running_harness.dart';

void main() {
  testWidgets('rebuilds on whole seconds since the anchor, unless paused', (
    tester,
  ) async {
    final clock = TestClock();
    final anchor = clock.time.subtract(const Duration(milliseconds: 600));
    var builds = 0;
    Widget ticker({required bool running}) => SecondTicker(
      anchor: anchor,
      now: clock.call,
      running: running,
      builder: (_) {
        builds++;
        return const SizedBox();
      },
    );
    await tester.pumpWidget(ticker(running: true));

    clock.time = clock.time.add(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 399));
    expect(builds, 1);
    await tester.pump(const Duration(milliseconds: 1));
    expect(builds, 2);

    await tester.pumpWidget(ticker(running: false));
    builds = 0;
    await tester.pump(const Duration(seconds: 5));
    expect(builds, 0);
  });
}
