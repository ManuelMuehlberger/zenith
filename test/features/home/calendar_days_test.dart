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

  testWidgets('a day opens its workout, two on one day are offered', (
    tester,
  ) async {
    final opened = <String>[];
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
        ),
      ),
    );

    // Two covers on the second, the earlier one in front at the lower left.
    final covers = find.byType(WorkoutCover);
    expect(covers, findsNWidgets(3));
    final sizes = [for (var i = 0; i < 3; i++) tester.getSize(covers.at(i))];
    // 26, 28 and 40 of 40, in the 42 of the calendar.
    for (final (i, width) in [27.3, 29.4, 42.0].indexed) {
      expect(sizes[i].width, closeTo(width, .01));
    }
    expect(
      tester.getTopLeft(covers.at(1)).dx,
      lessThan(tester.getTopLeft(covers.at(0)).dx),
    );
    // The open calendar keeps its rows of 48.
    expect(tester.widget<ZCalendar>(find.byType(ZCalendar)).compact, isFalse);
    await tester.tap(find.bySemanticsLabel('Today, Push day'));
    await tester.tap(
      find.bySemanticsLabel('Wednesday 2 December, Pull day and Run'),
    );
    await tester.pumpAndSettle();

    expect(opened, ['today']);
    expect(find.text('Wed 2 December'), findsOneWidget);
    expect(find.textContaining('2 workouts, '), findsOneWidget);
    await tester.tap(find.text('Run'));
    await tester.pumpAndSettle();
    expect(opened, ['today', 'late']);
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
        ),
      ),
    );

    await tester.tap(find.bySemanticsLabel('Today, Push day, 50 workouts'));

    expect(chosen, 1);
    expect(tester.getSize(find.byType(WorkoutCover).last).width, 38);
  });
}
