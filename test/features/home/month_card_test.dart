import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/features/home/home_data.dart';
import 'package:zenith/features/home/month_card.dart';
import 'package:zenith/ui/charts.dart';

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
    expect(tester.widget<ZCalendar>(find.byType(ZCalendar)).compact, isTrue);
    await expectAccessibleTargets(tester);
  });

  testWidgets('it frames the gold day', (tester) async {
    await pumpPart(
      tester,
      MonthCard(
        today: today,
        history: [workoutAt(today)],
        goldDay: GoldDay(day: DateTime(2026, 12, 22), number: 50),
        onWorkout: (_) {},
        onHistory: () {},
      ),
    );

    final days = tester.widget<ZCalendar>(find.byType(ZCalendar)).days;
    expect(days.single.gold, isTrue);
  });
}
