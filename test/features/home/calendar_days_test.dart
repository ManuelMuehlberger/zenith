import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/features/home/calendar_days.dart';
import 'package:zenith/features/home/home_data.dart';
import 'package:zenith/ui/charts.dart';
import 'package:zenith/ui/cover.dart';
import 'package:zenith/ui/surfaces.dart';

import 'home_harness.dart';

void main() {
  final history = [
    workoutAt(DateTime(2026, 12, 22, 9), id: 'today', name: 'Push day'),
    workoutAt(DateTime(2026, 12, 2, 19), id: 'late', name: 'Run'),
    workoutAt(DateTime(2026, 12, 2, 8), id: 'early', name: 'Pull day'),
    workoutAt(DateTime(2026, 11, 30, 8), id: 'before'),
  ];

  test('workouts are counted by month', () {
    expect(workoutsInMonth(history, DateTime(2026, 12)), 3);
    expect(workoutsInMonth(history, DateTime(2026, 10)), 0);
  });

  testWidgets('a day opens its workout, two on one day open the history', (
    tester,
  ) async {
    final opened = <String>[];
    var histories = 0;
    await pumpPart(
      tester,
      ZCard(
        surface: ZSurface.night,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: MonthDays(
          month: DateTime(2026, 12),
          today: today,
          history: history,
          onWorkout: opened.add,
          onHistory: () => histories++,
        ),
      ),
    );

    expect(find.byType(WorkoutCover), findsNWidgets(2));
    expect(tester.getSize(find.byType(WorkoutCover).first).width, 42);
    // The open calendar keeps its rows of 48.
    expect(tester.widget<ZCalendar>(find.byType(ZCalendar)).compact, isFalse);
    await tester.tap(find.bySemanticsLabel('Today, Push day'));
    await tester.tap(
      find.bySemanticsLabel('Wednesday 2 December, Pull day, Run'),
    );

    expect(opened, ['today']);
    expect(histories, 1);
  });

  testWidgets('the gold day is chosen first, where it can be', (tester) async {
    var chosen = 0;
    await pumpPart(
      tester,
      ZCard(
        surface: ZSurface.night,
        child: MonthDays(
          month: DateTime(2026, 12),
          today: today,
          history: history,
          goldDay: GoldDay(day: DateTime(2026, 12, 22), number: 50),
          onDay: () => chosen++,
          onWorkout: (_) => fail('opened'),
          onHistory: () {},
        ),
      ),
    );

    await tester.tap(find.bySemanticsLabel('Today, Push day, 50 workouts'));

    expect(chosen, 1);
    expect(tester.getSize(find.byType(WorkoutCover).last).width, 38);
  });
}
