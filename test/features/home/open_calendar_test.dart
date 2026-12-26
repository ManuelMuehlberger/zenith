import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/features/home/home_data.dart';
import 'package:zenith/features/home/open_calendar.dart';
import 'package:zenith/theme/zenith_tokens.dart';
import 'package:zenith/ui/surfaces.dart';

import '../../helpers/dark.dart';
import '../../helpers/redesign_checks.dart';
import 'home_harness.dart';

void main() {
  testWidgets('months can be chosen, and it closes', (tester) async {
    final history = sample().history.workouts;
    final months = <DateTime>[];
    var closed = 0;
    var all = 0;
    await pumpPart(
      tester,
      ZCard(
        surface: ZSurface.night,
        padding: EdgeInsets.zero,
        child: OpenCalendar(
          today: today,
          history: history,
          month: DateTime(2026, 12),
          onMonth: months.add,
          onClose: () => closed++,
          onWorkout: (_) {},
          onHistory: () => all++,
        ),
      ),
    );

    // The month stands alone, its count is only read out.
    expect(find.text('Oct'), findsOneWidget);
    expect(find.text('12'), findsOneWidget, reason: 'the 12th of December');
    await tester.tap(find.bySemanticsLabel('October, 12 workouts'));
    await tester.tap(find.bySemanticsLabel('Close'));
    await tester.tap(find.bySemanticsLabel('All workouts, 51'));

    expect(months, [DateTime(2026, 10)]);
    expect((closed, all), (1, 1));
    await expectAccessibleTargets(tester);
  });

  testWidgets('a chosen gold day without a medal shows its cover', (
    tester,
  ) async {
    final opened = <String>[];
    await pumpPart(
      tester,
      ZCard(
        surface: ZSurface.night,
        child: OpenCalendar(
          today: today,
          history: [workoutAt(DateTime(2026, 12, 19, 9))],
          month: DateTime(2026, 12),
          goldDay: GoldDay(day: DateTime(2026, 12, 19), number: 150),
          chosen: true,
          onMonth: (_) {},
          onClose: () {},
          onWorkout: opened.add,
          onHistory: () {},
        ),
      ),
    );

    await tester.tap(
      find.bySemanticsLabel('150 workouts, Saturday 19 December'),
    );

    expect(opened, ['w']);
  });

  testWidgets('the chosen month stays white with dark words in dark', (
    tester,
  ) async {
    await pumpPart(
      tester,
      inDark(
        ZCard(
          surface: ZSurface.night,
          child: OpenCalendar(
            today: today,
            history: sample().history.workouts,
            month: DateTime(2026, 12),
            onMonth: (_) {},
            onClose: () {},
            onWorkout: (_) {},
            onHistory: () {},
          ),
        ),
      ),
    );

    expect(groundsOf(tester, find.text('Dec')), [ZColors.dark.paper]);
    expectTextsRead(
      tester,
      find.ancestor(of: find.text('Oct'), matching: find.byType(Row)).first,
    );
  });
}
