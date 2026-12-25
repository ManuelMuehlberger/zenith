import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/ui/medals/medal_number.dart';

/// Lets the medals on screen load and draw, which takes real time.
Future<void> drawMedals(WidgetTester tester, {int rounds = 12}) async {
  for (var round = 0; round < rounds; round++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 60)),
    );
    await tester.pump();
  }
}

/// Call once in main, so that no test waits for the fields of another.
void forgetMedalsAfterEach() => tearDown(forgetMedalNumbers);
