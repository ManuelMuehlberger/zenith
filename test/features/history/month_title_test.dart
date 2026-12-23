import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/features/history/history_data.dart';
import 'package:zenith/features/history/month_title.dart';

import 'history_harness.dart';

void main() {
  testWidgets('names the month and counts its workouts', (tester) async {
    final stores = sampleStores();
    final month = HistoryData.read(stores).months.first;

    await pumpCard(tester, MonthTitle(month, today: sampleDay));

    expect(find.text('December'), findsOneWidget);
    expect(find.text('9 workouts'), findsOneWidget);
  });

  testWidgets('wraps with large text', (tester) async {
    final month = HistoryMonth(DateTime(2025, 9), const []);

    await pumpCard(
      tester,
      MonthTitle(month, today: sampleDay),
      textScale: 2,
      width: 360,
    );

    expect(find.text('September 2025'), findsOneWidget);
    expect(find.text('0 workouts'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
