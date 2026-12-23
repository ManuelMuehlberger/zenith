import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/features/home/month_card.dart';

import '../../helpers/redesign_checks.dart';
import 'home_harness.dart';

void main() {
  MonthCard card({List<DateTime> days = const []}) => MonthCard(
    today: today,
    history: [for (final day in days) workoutAt(day)],
    onWorkout: (_) {},
    onHistory: () {},
  );

  testWidgets('a month without workouts says so', (tester) async {
    await pumpPart(tester, card());

    expect(find.text('December'), findsOneWidget);
    expect(find.text('No workouts yet'), findsOneWidget);
  });

  testWidgets('it counts the workouts of the month', (tester) async {
    await pumpPart(tester, card(days: [today]));

    expect(find.text('1 workout'), findsOneWidget);
    await expectAccessibleTargets(tester);
  });
}
