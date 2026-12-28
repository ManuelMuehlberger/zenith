import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/domain/insights.dart';
import 'package:zenith/features/insights/workout_cards.dart';
import 'package:zenith/theme/palettes.dart';
import 'package:zenith/ui/cover.dart';

import '../../helpers/dark.dart';
import '../../helpers/redesign_checks.dart';
import 'insights_harness.dart';

void main() {
  testWidgets('shows the covers of 7 days, four to a row', (tester) async {
    final opened = <String>[];
    var history = 0;
    final data = read();

    await pumpCard(
      tester,
      WeekWorkoutsCard(
        data: data,
        onHistory: () => history++,
        onWorkout: opened.add,
      ),
    );
    await tap(tester, 'Push day, Wed 16 Dec');
    await tap(tester, '3 workouts, 2 h 46 min');

    expect(
      tester.widget<WorkoutCover>(find.byType(WorkoutCover).first).size,
      75,
    );
    expect(find.text('Wed 16'), findsOneWidget);
    expect(opened, [data.workouts.first.id]);
    expect(history, 1);
    await expectAccessibleTargets(tester);
  });

  testWidgets('shows two covers to a row with large text', (tester) async {
    await pumpCard(
      tester,
      WeekWorkoutsCard(data: read(), onHistory: () {}, onWorkout: (_) {}),
      textScale: 2,
      width: 360,
    );

    final covers = find.byType(WorkoutCover);
    expect(
      tester.getTopLeft(covers.last).dy,
      greaterThan(tester.getBottomLeft(covers.first).dy),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('opens a day of the calendar, two of them in a sheet', (
    tester,
  ) async {
    final stores = sampleStores();
    await repeatToday(stores, stores.history.workouts.first);
    final opened = <String>[];
    var history = 0;

    Future<void> show() => pumpCard(
      tester,
      CalendarCard(
        data: read(Timeframe.weeks4, stores),
        onHistory: () => history++,
        onWorkout: opened.add,
      ),
    );

    await show();
    await tap(tester, 'Pull day, Thu 26 November');
    expect(opened, hasLength(1));
    expect(find.textContaining('min average'), findsOneWidget);

    await repeatToday(stores, stores.history.workouts.first);
    await show();
    await tap(tester, RegExp('^Tuesday 22 December, .* and '));
    expect(find.textContaining('2 workouts, '), findsOneWidget);
    expect(history, 0);
    expect(opened, hasLength(1));
  });

  testWidgets('shows a dot for every workout of 6 months', (tester) async {
    var taps = 0;

    await pumpCard(
      tester,
      WorkoutsTile(data: read(Timeframe.months6), onTap: () => taps++),
    );
    await tester.tap(find.text('51'));

    expect(find.text('2.8 a week'), findsOneWidget);
    expect(taps, 1);
  });

  testWidgets('counts the workouts of the last 26 weeks only', (tester) async {
    // More than half a year after the first workout.
    final stores = sampleStores(SampleVariant.full, DateTime(2027, 3, 1, 18));
    final data = read(Timeframe.months6, stores);
    final from = DateTime(2026, 9, 7);
    final counted = stores.history.workouts
        .where((w) => !w.startedAt.isBefore(from))
        .length;

    await pumpCard(tester, WorkoutsTile(data: data, onTap: () {}));

    expect(data.dots.weeks, hasLength(26));
    expect(counted, lessThan(stores.history.workouts.length));
    expect(find.text('$counted'), findsOneWidget);
    // 25 whole weeks and the Monday of this one.
    final average = (counted / (176 / 7) * 10).round() / 10;
    expect(find.text('$average a week'), findsOneWidget);
  });

  testWidgets('the dots of 6 months stand out in dark', (tester) async {
    await pumpCard(
      tester,
      inDark(WorkoutsTile(data: read(Timeframe.months6), onTap: () {})),
    );

    expect(
      find.descendant(
        of: find.byType(WorkoutsTile),
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is CustomPaint &&
              '${widget.painter.runtimeType}' == '_DotsPainter',
        ),
      ),
      paints..circle(color: ChartTones.dark.bar),
    );
  });
}
