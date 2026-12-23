import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/features/running/open_exercise.dart';

import 'running_harness.dart';

void main() {
  testWidgets('opens one exercise, with the rest before the next set', (
    tester,
  ) async {
    await Running.pump(tester);

    expect(find.byType(OpenExercise), findsOneWidget);
    final logged = tester.getTopLeft(find.bySemanticsLabel('Edit set 1')).dy;
    final rest = tester.getTopLeft(find.text('1:12')).dy;
    final next = tester.getTopLeft(find.text('Log set 2')).dy;
    expect(rest, inExclusiveRange(logged, next));
  });

  testWidgets('reads an open set as one line', (tester) async {
    await Running.pump(tester);

    expect(
      find.bySemanticsLabel('Set 3, 40 kg × 8, last time 40 kg × 6'),
      findsOneWidget,
    );
  });
}
