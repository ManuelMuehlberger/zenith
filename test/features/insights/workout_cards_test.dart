import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/insights.dart';
import 'package:zenith/features/insights/workout_cards.dart';
import 'package:zenith/ui/cover.dart';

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

  testWidgets('opens a day of the calendar, two of them the history', (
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
    await tap(tester, RegExp(r'Tue 22 December'));
    expect(history, 1);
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
}
