import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/features/history/calendar_month_card.dart';
import 'package:zenith/features/history/history_data.dart';
import 'package:zenith/features/history/history_page.dart';
import 'package:zenith/features/history/list_month_card.dart';
import 'package:zenith/features/history/overview_card.dart';
import 'package:zenith/features/history/past_workout_page.dart';
import 'package:zenith/features/history/workout_filter.dart';
import 'package:zenith/features/history/workout_row.dart';
import 'package:zenith/features/history/workout_time_page.dart';

import '../../helpers/redesign_checks.dart';
import 'history_harness.dart';

Future<void> _pump(
  WidgetTester tester, [
  SampleStores? stores,
  double textScale = 1,
  Size size = referenceSize,
]) async {
  await pumpZ(
    tester,
    const HistoryPage(),
    stores: stores ?? sampleStores(),
    textScale: textScale,
    size: size,
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('starts with the calendar and switches to the list', (
    tester,
  ) async {
    await _pump(tester);
    expect(find.byType(CalendarMonthCard), findsWidgets);
    expect(find.byType(ListMonthCard), findsNothing);

    await tap(tester, 'List');

    expect(find.byType(ListMonthCard), findsWidgets);
    expect(find.byType(CalendarMonthCard), findsNothing);
  });

  testWidgets('opens the workout time and a workout', (tester) async {
    await _pump(tester);
    await tester.tap(find.byType(OverviewCard));
    await tester.pumpAndSettle();
    expect(find.byType(WorkoutTimePage), findsOneWidget);
    await tap(tester, 'Back');

    await tap(tester, 'Wed 16 December, Push day');

    expect(find.byType(PastWorkoutPage), findsOneWidget);
  });

  testWidgets('a deleted workout is gone and Undo brings it back', (
    tester,
  ) async {
    final stores = sampleStores();
    final workout = december(stores, 16);
    await _pump(tester, stores);
    await tap(tester, 'List');
    await tap(tester, RegExp('^Push day, Wed 16 Dec'));

    await tap(tester, 'More');
    await tap(tester, 'Delete workout');

    expect(find.byType(PastWorkoutPage), findsNothing);
    expect(find.text('Push day deleted'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('^Push day, Wed 16')), findsNothing);
    await tap(tester, 'Undo');
    expect(stored(stores, workout.id).name, 'Push day');
    expect(find.bySemanticsLabel(RegExp('^Push day, Wed 16')), findsOneWidget);
  });

  testWidgets('without workouts there is only the running month', (
    tester,
  ) async {
    await _pump(tester, sampleStores(SampleVariant.empty));

    expect(find.byType(OverviewCard), findsNothing);
    expect(find.text('0 workouts'), findsOneWidget);
    await tap(tester, 'List');
    expect(find.byType(ListMonthCard), findsOneWidget);
  });

  testWidgets('three years are built as they are scrolled to', (tester) async {
    final stores = sampleStores(SampleVariant.empty);
    for (var i = 0; i < 600; i++) {
      add(stores, id: 'n$i', at: DateTime(2026, 12, 22 - (i * 1.8).floor(), 9));
    }
    await _pump(tester, stores);

    for (final view in ['Calendar', 'List']) {
      await tap(tester, view);
      final built = find.byWidgetPredicate(
        (w) => w is CalendarMonthCard || w is ListMonthCard,
        skipOffstage: false,
      );
      expect(built.evaluate().length, lessThan(5));
      for (var i = 0; i < 6; i++) {
        await tester.fling(
          find.byType(Scrollable).first,
          const Offset(0, -900),
          4000,
        );
        await tester.pumpAndSettle();
      }
      expect(built.evaluate().length, lessThan(8));
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('shows only the chosen workout, in both views', (tester) async {
    final stores = sampleStores();
    final group = HistoryData.read(stores).groups.first;
    final said = timesOfText(group);
    await _pump(tester, stores);
    final months = find.byType(CalendarMonthCard, skipOffstage: false);
    CalendarMonthCard first() => tester.widget(months.first);
    expect(first().only, isNull);
    expect(find.text(said), findsNothing);

    await tap(tester, said);

    expect(find.text(said), findsOneWidget);
    expect(first().only, group.ids);
    expect(
      tester.getSemantics(find.bySemanticsLabel(said).first),
      isSemantics(isSelected: true),
    );
    await tap(tester, 'List');
    final rows = tester.widgetList<WorkoutRow>(find.byType(WorkoutRow));
    expect(rows, isNotEmpty);
    expect(rows.map((row) => row.workout.name).toSet(), {group.name});
    final cards = tester.widgetList<ListMonthCard>(find.byType(ListMonthCard));
    expect(
      cards.map((card) => card.month.workouts).any((w) => w.isEmpty),
      false,
    );

    await tap(tester, 'All');
    expect(find.text(said), findsNothing);
  });

  testWidgets('a second tap goes back, and leaving forgets it', (tester) async {
    final stores = sampleStores();
    final said = timesOfText(HistoryData.read(stores).groups.first);
    await _pump(tester, stores);

    await tap(tester, said);
    await tap(tester, said);
    expect(find.text(said), findsNothing);

    await tap(tester, said);
    await tester.pumpWidget(const SizedBox.shrink());
    await _pump(tester, stores);
    expect(find.text(said), findsNothing);
  });

  testWidgets('offers no choice with only one workout', (tester) async {
    final stores = sampleStores(SampleVariant.empty);
    add(stores, id: 'a', at: DateTime(2026, 12, 1));
    add(stores, id: 'b', at: DateTime(2026, 12, 2));

    await _pump(tester, stores);

    expect(find.byType(WorkoutFilter), findsNothing);
  });

  testWidgets('has accessible targets in both views', (tester) async {
    await _pump(tester);
    await expectAccessibleTargets(tester);
    await tap(tester, 'List');
    await expectAccessibleTargets(tester);
  });

  testWidgets('fits large text on a narrow screen', (tester) async {
    final stores = sampleStores();
    final group = HistoryData.read(stores).groups.first;
    await _pump(tester, stores, 2, const Size(320, 700));
    expect(tester.takeException(), isNull);
    await tap(tester, timesOfText(group));

    await tap(tester, 'List');

    expect(tester.takeException(), isNull);
  });

  testWidgets('is still with reduced motion', (tester) async {
    await expectStillWhenCalm(
      tester,
      const HistoryPage(),
      stores: sampleStores(),
    );
  });
}
