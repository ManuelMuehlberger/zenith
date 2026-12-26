import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/insights.dart';
import 'package:zenith/domain/profile.dart';
import 'package:zenith/features/strength/lift_sheet.dart';

import '../../helpers/redesign_checks.dart';
import 'strength_harness.dart';

void main() {
  test('orders the exercises by their first workout', () {
    final stores = sampleStores();
    final ordered = inTrainingOrder(
      stores.insights.strength(Timeframe.weeks4).exercises,
      stores.history.workouts,
    );

    expect(ordered.take(5).map((e) => e.exercise.name), [
      'Bench press',
      'Overhead press',
      'Incline dumbbell',
      'Lateral raise',
      'Barbell row',
    ]);
  });

  testWidgets('returns the tapped exercise', (tester) async {
    String? chosen;
    await pumpZ(
      tester,
      Builder(
        builder: (context) => TextButton(
          onPressed: () async => chosen = await chooseLift(
            context,
            exercises: [
              strength('Bench press', percent: 20),
              strength('Once', percent: null, ago: const [2]),
            ],
            unit: WeightUnit.kg,
          ),
          child: const Text('Open'),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();

    expect(find.text('All lifts'), findsOneWidget);
    // Since the first workout, in kg and never in percent.
    expect(find.text('+10 kg'), findsOneWidget);
    expect(find.textContaining('%'), findsNothing);
    expect(find.text('max  60 kg'), findsOneWidget);
    expect(find.text('Not yet'), findsNothing);
    await tester.tap(find.text('Once'));
    await tester.pumpAndSettle();
    expect(chosen, 'Once');
  });

  testWidgets('scrolls a long list in a sheet of fixed height', (tester) async {
    await pumpZ(
      tester,
      Builder(
        builder: (context) => TextButton(
          onPressed: () => chooseLift(
            context,
            exercises: [for (var i = 1; i <= 20; i++) strength('Lift $i')],
            unit: WeightUnit.kg,
          ),
          child: const Text('Open'),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();

    final list = find.byType(SingleChildScrollView).last;
    expect(tester.getSize(list).height, 560);
    await tester.ensureVisible(find.text('Lift 20'));
    await tester.pumpAndSettle();
    expect(find.text('Lift 20').hitTestable(), findsOneWidget);
  });
}
