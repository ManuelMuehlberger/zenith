import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/features/history/calendar_month_card.dart';
import 'package:zenith/features/history/history_data.dart';
import 'package:zenith/ui/cover.dart';
import 'package:zenith/ui/surfaces.dart';

import '../../helpers/redesign_checks.dart';
import 'history_harness.dart';

void main() {
  testWidgets('opens the workout of a day', (tester) async {
    final stores = sampleStores();
    String? opened;
    await pumpCard(
      tester,
      CalendarMonthCard(
        HistoryData.read(stores).months.first,
        today: sampleDay,
        onWorkout: (id) => opened = id,
      ),
    );

    await tap(tester, 'Wed 16 December, Push day');

    expect(opened, december(stores, 16).id);
    await expectAccessibleTargets(tester);
  });

  testWidgets('asks which of two workouts of a day', (tester) async {
    final stores = sampleStores();
    add(stores, id: 'early', at: DateTime(2026, 12, 16, 7, 30));
    String? opened;
    await pumpCard(
      tester,
      CalendarMonthCard(
        HistoryData.read(stores).months.first,
        today: sampleDay,
        onWorkout: (id) => opened = id,
      ),
    );

    await tap(tester, 'Wednesday 16 December, Run and Push day');
    expect(opened, isNull);
    expect(find.byType(ZRow), findsNWidgets(2));
    expect(find.textContaining('2 workouts, '), findsOneWidget);
    expect(find.textContaining(', 17:40'), findsOneWidget);
    await tester.tap(find.text('Run'));
    await tester.pumpAndSettle();

    expect(opened, 'early');
    expect(find.byType(ZRow), findsNothing);
  });

  testWidgets('dims the days without the chosen workout', (tester) async {
    final stores = sampleStores();
    add(stores, id: 'early', at: DateTime(2026, 12, 16, 7, 30));
    final month = HistoryData.read(stores).months.first;
    Future<int> dimmed(Set<String>? only) async {
      await pumpCard(
        tester,
        CalendarMonthCard(
          month,
          today: sampleDay,
          onWorkout: (_) {},
          only: only,
        ),
      );
      return tester
          .widgetList<Opacity>(find.byType(Opacity))
          .where((o) => o.opacity == 0.2)
          .length;
    }

    final days = {for (final w in month.workouts) w.startedAt.day}.length;
    expect(await dimmed(null), 0);
    // A day with a chosen workout keeps its colour, also with another one.
    expect(await dimmed({'early'}), days - 1);
    expect(await dimmed({}), days);
  });

  testWidgets('a day with the chosen workout shows only its cover', (
    tester,
  ) async {
    final stores = sampleStores();
    add(stores, id: 'early', at: DateTime(2026, 12, 16, 7, 30));
    final month = HistoryData.read(stores).months.first;
    Future<int> covers(Set<String>? only) async {
      await pumpCard(
        tester,
        CalendarMonthCard(
          month,
          today: sampleDay,
          onWorkout: (_) {},
          only: only,
        ),
      );
      return find.byType(WorkoutCover).evaluate().length;
    }

    final all = await covers(null);
    expect(await covers({'early'}), all - 1);
  });
}
