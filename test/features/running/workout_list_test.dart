import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/features/running/workout_list.dart';

import 'running_harness.dart';

void main() {
  testWidgets('lists the exercises and ends with Add exercise', (tester) async {
    await Running.pump(tester);

    expect(find.byType(WorkoutList), findsOneWidget);
    final names = [
      'Bench press',
      'Overhead press',
      'Incline dumbbell',
      'Lateral raise',
      'Add exercise',
    ];
    final tops = [
      for (final name in names) tester.getTopLeft(find.text(name)).dy,
    ];
    expect(tops, [...tops]..sort());
    expect(find.text('Finish workout'), findsNothing);
  });
}
