import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/ui/charts.dart';

import '../helpers/redesign_checks.dart';

void main() {
  testWidgets('a tap selects a bar', (tester) async {
    int? selected;
    await pumpZ(
      tester,
      ZBars(
        values: const [1, 2, 3, 4],
        onSelected: (index) => selected = index,
        describe: (index) => 'bar $index',
      ),
    );

    await tester.tapAt(
      tester.getTopLeft(find.byType(ZBars)) + const Offset(10, 60),
    );

    expect(selected, 0);
  });

  testWidgets('a day with a workout can be tapped', (tester) async {
    DateTime? tapped;
    await pumpZ(
      tester,
      ZCalendar(
        from: DateTime(2026, 12),
        to: DateTime(2026, 12, 31),
        today: DateTime(2026, 12, 22),
        days: [
          ZCalendarDay(
            date: DateTime(2026, 12, 16),
            cover: const Text('cover'),
            label: 'Push day',
          ),
        ],
        onTap: (date) => tapped = date,
      ),
    );

    await tester.tap(find.text('cover'));

    expect(tapped, DateTime(2026, 12, 16));
    expect(find.text('31'), findsOneWidget);
  });

  testWidgets('goal and medal are read out', (tester) async {
    await pumpZ(
      tester,
      const Column(
        children: [
          GoalDiscs(done: 2, goal: 3),
          Medal(value: '70', unit: 'kg', kind: MedalKind.record, size: 104),
        ],
      ),
    );

    expect(find.bySemanticsLabel('2 of 3 workouts this week'), findsOneWidget);
    expect(find.bySemanticsLabel('70 kg'), findsOneWidget);
    expect(tester.getSize(find.byType(Medal)), const Size(104, 104));
  });
}
