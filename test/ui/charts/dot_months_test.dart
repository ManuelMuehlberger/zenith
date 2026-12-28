import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/theme/palettes.dart';
import 'package:zenith/theme/zenith_tokens.dart';
import 'package:zenith/ui/charts/dot_months.dart';

import '../../helpers/redesign_checks.dart';

final _today = DateTime(2026, 12, 2);

Widget _months(Set<DateTime> days) => ColoredBox(
  color: ChartPalette.calendarTrack,
  child: SizedBox(
    width: 330,
    child: DotMonths(today: _today, workoutDays: days),
  ),
);

Finder get _december => find
    .descendant(of: find.byType(DotMonths), matching: find.byType(CustomPaint))
    .last;

void main() {
  testWidgets('names the months and only reads out their counts', (
    tester,
  ) async {
    await pumpZ(
      tester,
      _months({DateTime(2026, 10, 5), DateTime(2026, 12, 1)}),
    );

    expect(
      find.bySemanticsLabel('Oct, 1 workout, Nov, 0 workouts, Dec, 1 workout'),
      findsOneWidget,
    );
    final shown = find.descendant(
      of: find.byType(DotMonths),
      matching: find.byType(Text),
    );
    expect(tester.widgetList<Text>(shown).map((t) => t.data), [
      'Oct',
      'Nov',
      'Dec',
    ]);
  });

  testWidgets('glows for trained days and for today', (tester) async {
    await pumpZ(tester, _months({DateTime(2026, 12, 1)}));

    // The first of December 2026 is a Tuesday.
    expect(
      _december,
      paints
        ..circle(radius: 8, color: ChartPalette.dotHalo)
        ..circle(radius: 5, color: ChartPalette.dotGlow)
        ..circle(radius: 4, color: ChartPalette.dotOn)
        ..circle(radius: 10, color: ChartPalette.todayHalo)
        ..circle(radius: 5, color: ChartPalette.todayGlow)
        ..circle(radius: 4)
        ..circle(radius: 3, color: ChartTones.light.dotAhead),
    );
  });

  testWidgets('a past day without a workout is a small dot', (tester) async {
    await pumpZ(tester, _months(const {}));

    expect(
      _december,
      paints..circle(radius: 3, color: ChartTones.light.dotOff),
    );
  });

  testWidgets('large text fits', (tester) async {
    await expectFitsLargeText(tester, _months({DateTime(2026, 12, 1)}));
  });

  testWidgets('the gold day is a larger gold dot', (tester) async {
    await pumpZ(
      tester,
      SizedBox(
        width: 330,
        child: DotMonths(
          today: _today,
          workoutDays: {DateTime(2026, 12)},
          goldDay: DateTime(2026, 12),
        ),
      ),
    );

    expect(
      _december,
      paints..something(
        (method, arguments) => method == #drawCircle && arguments[1] == 5.5,
      ),
    );
  });

  testWidgets('past and coming days stay apart in dark', (tester) async {
    await pumpZ(tester, _months(const {}));
    await pumpZ(tester, _months(const {}), dark: true);
    await tester.pumpAndSettle();

    expect(
      _december,
      paints
        ..circle(color: ChartTones.dark.dotOff)
        // Today and its two lights.
        ..circle()
        ..circle()
        ..circle(color: ZColors.dark.accent)
        ..circle(color: ChartTones.dark.dotAhead),
    );
  });

  testWidgets('a day with two workouts has a ring around its dot', (
    tester,
  ) async {
    await pumpZ(
      tester,
      _months({DateTime(2026, 12, 1, 8), DateTime(2026, 12, 1, 18)}),
    );

    expect(
      find.bySemanticsLabel(
        'Oct, 0 workouts, Nov, 0 workouts, Dec, 2 workouts',
      ),
      findsOneWidget,
    );
    final ring = paints
      ..something(
        (method, arguments) => method == #drawCircle && arguments[1] == 6.5,
      );
    expect(_december, ring);

    await pumpZ(tester, _months({DateTime(2026, 12, 1, 8)}));
    expect(_december, isNot(ring));
  });
}
