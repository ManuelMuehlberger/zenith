import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/profile.dart';
import 'package:zenith/features/history/past_header_card.dart';

import '../../helpers/redesign_checks.dart';
import 'history_harness.dart';

void main() {
  testWidgets('names the workout and counts what was done', (tester) async {
    final stores = sampleStores();
    await pumpCard(
      tester,
      PastHeaderCard(
        december(stores, 16),
        today: sampleDay,
        unit: WeightUnit.kg,
      ),
    );

    expect(find.text('Wednesday 16 December\n17:40'), findsOneWidget);
    expect(find.text('52'), findsOneWidget);
    expect(find.text('13'), findsOneWidget);
    expect(find.text('3,900'), findsOneWidget);
    expect(find.text('kg lifted'), findsOneWidget);
  });

  testWidgets('converts to lb and fits large text', (tester) async {
    await pumpCard(
      tester,
      PastHeaderCard(
        december(sampleStores(), 16),
        today: sampleDay,
        unit: WeightUnit.lb,
      ),
      textScale: 2,
      width: 360,
    );

    expect(find.text('8,598'), findsOneWidget);
    expect(find.text('lb lifted'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the minutes can be changed where that is offered', (
    tester,
  ) async {
    var taps = 0;
    final workout = december(sampleStores(), 16);
    await pumpCard(
      tester,
      PastHeaderCard(
        workout,
        today: sampleDay,
        unit: WeightUnit.kg,
        onEditMinutes: () => taps++,
      ),
      textScale: 2,
      width: 360,
    );

    await expectAccessibleTargets(tester);
    await tester.tap(find.bySemanticsLabel('Workout time, 52 minutes, change'));

    expect(taps, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('cardio alone has nothing lifted', (tester) async {
    final workout = add(
      sampleStores(),
      id: 'run',
      at: sampleDay,
      exercises: [cardio()],
    );

    await pumpCard(
      tester,
      PastHeaderCard(workout, today: sampleDay, unit: WeightUnit.kg),
    );

    expect(find.text('set'), findsOneWidget);
    expect(find.textContaining('lifted'), findsNothing);
  });
}
