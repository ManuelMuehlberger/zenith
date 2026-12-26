import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/insights.dart';
import 'package:zenith/features/body_weight/body_weight_page.dart';
import 'package:zenith/features/body_weight/history_chart.dart';

import 'body_weight_harness.dart';

const _page = BodyWeightPage();

WeightBook _book() => WeightBook(
  entries: [
    BodyWeightEntry(date: DateTime(2026, 12, 16), kg: 77),
    BodyWeightEntry(date: DateTime(2026, 12, 18), kg: 77.5),
    BodyWeightEntry(date: DateTime(2026, 12, 20), kg: 78.4),
  ],
);

void main() {
  testWidgets('shows the entry that is tapped, and the latest again', (
    tester,
  ) async {
    await pumpBook(tester, _page, book: _book());
    final chart = tester.getRect(find.byType(HistoryChart));

    await tester.tapAt(chart.centerLeft + const Offset(20, 0));
    await tester.pumpAndSettle();
    expect(find.text('Wed 16 Dec'), findsOneWidget);
    expect(find.text('77.0 kg'), findsOneWidget);

    await tester.tapAt(chart.centerLeft + const Offset(20, 0));
    await tester.pumpAndSettle();
    expect(find.text('Sun 20 Dec'), findsOneWidget);
  });

  testWidgets('goes through the entries by screen reader', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpBook(tester, _page, book: _book());
    final node = tester.getSemantics(
      find.bySemanticsLabel('Past weights, drag to look back'),
    );
    expect(node.value, '78.4 kg, Sun 20 Dec');

    tester.semantics.decrease(
      find.semantics.byLabel('Past weights, drag to look back'),
    );
    await tester.pumpAndSettle();

    expect(find.text('Fri 18 Dec'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('returns to the latest entry after a save', (tester) async {
    await pumpBook(tester, _page, book: _book());
    final chart = tester.getRect(find.byType(HistoryChart));
    await tester.tapAt(chart.centerLeft + const Offset(20, 0));
    await tester.pumpAndSettle();

    await tapLabel(tester, 'Save for today');

    expect(inHistory('Today'), findsOneWidget);
    expect(find.text('Wed 16 Dec'), findsNothing);
  });

  testWidgets('returns to the latest entry when today is replaced', (
    tester,
  ) async {
    await pumpBook(tester, _page, book: WeightBook(entries: days(3, ago: 0)));
    final chart = tester.getRect(find.byType(HistoryChart));
    await tester.tapAt(chart.centerLeft + const Offset(20, 0));
    await tester.pumpAndSettle();

    await tester.tap(onRuler('Change'));
    await tester.pumpAndSettle();
    await tapLabel(tester, '0.1 kg more');
    await tapLabel(tester, 'Save for today');

    expect(inHistory('Today'), findsOneWidget);
  });

  testWidgets('has no change line with one entry', (tester) async {
    await pumpBook(tester, _page, book: WeightBook(entries: days(1)));

    expect(find.byType(HistoryChart), findsOneWidget);
    expect(find.textContaining('in 7 days'), findsNothing);
  });

  testWidgets('offers to change a day only once it is chosen', (tester) async {
    await pumpBook(tester, _page, book: _book());
    expect(inHistory('Change'), findsNothing);
    expect(inHistory('in 7 days'), findsOneWidget);

    final chart = tester.getRect(find.byType(HistoryChart));
    await tester.tapAt(chart.centerLeft + const Offset(20, 0));
    await tester.pumpAndSettle();

    expect(inHistory('Change'), findsOneWidget);
    expect(inHistory('in 7 days'), findsNothing);
    // The chart stands still when the button comes.
    expect(tester.getRect(find.byType(HistoryChart)), chart);
  });

  testWidgets('opens the days behind an average, and goes back', (
    tester,
  ) async {
    await pumpBook(tester, _page, book: WeightBook(entries: days(400, ago: 0)));
    await tapLabel(tester, 'Timeframe, now 7 days. Change it');
    await tapLabel(tester, '6 months');

    final chart = tester.getRect(find.byType(HistoryChart));
    await tester.tapAt(chart.center);
    await tester.pumpAndSettle();
    expect(find.textContaining(', average'), findsOneWidget);
    await tester.tap(find.text('See days'));
    await tester.pumpAndSettle();
    expect(find.textContaining(', average'), findsNothing);
    expect(find.text('See days'), findsNothing);

    await tester.tap(find.text('Back'));
    await tester.pumpAndSettle();
    expect(find.textContaining(', average'), findsOneWidget);
    expect(find.text('Back'), findsNothing);
  });

  testWidgets('another timeframe leaves the days of an average', (
    tester,
  ) async {
    await pumpBook(tester, _page, book: WeightBook(entries: days(400, ago: 0)));
    await tapLabel(tester, 'Timeframe, now 7 days. Change it');
    await tapLabel(tester, '6 months');
    await tester.tapAt(tester.getCenter(find.byType(HistoryChart)));
    await tester.pumpAndSettle();
    await tester.tap(find.text('See days'));
    await tester.pumpAndSettle();

    await tapLabel(tester, 'Timeframe, now 6 months. Change it');
    await tapLabel(tester, '4 weeks');

    expect(find.text('Back'), findsNothing);
    expect(inHistory('in 4 weeks'), findsOneWidget);
  });
}
