import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/features/history/history_data.dart';
import 'package:zenith/features/history/list_month_card.dart';
import 'package:zenith/features/history/workout_row.dart';

import 'history_harness.dart';

void main() {
  testWidgets('lists the workouts of the month and opens one', (tester) async {
    final stores = sampleStores();
    String? opened;

    await pumpCard(
      tester,
      ListMonthCard(
        HistoryData.read(stores).months.first,
        today: sampleDay,
        onWorkout: (id) => opened = id,
      ),
    );

    expect(find.byType(WorkoutRow), findsNWidgets(9));
    expect(find.text('Yesterday'), findsOneWidget);
    await tap(tester, RegExp('^Push day, Wed 16 Dec'));
    expect(opened, december(stores, 16).id);
  });
}
