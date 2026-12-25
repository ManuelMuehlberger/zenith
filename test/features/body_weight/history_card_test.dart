import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/insights.dart';
import 'package:zenith/features/body_weight/body_weight_page.dart';
import 'package:zenith/features/body_weight/history_chart.dart';

import 'body_weight_harness.dart';

const _page = BodyWeightPage();

WeightBook _book() => WeightBook(
  entries: [
    BodyWeightEntry(date: DateTime(2026, 11), kg: 77),
    BodyWeightEntry(date: DateTime(2026, 11, 20), kg: 77.5),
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
    expect(find.text('1 November'), findsOneWidget);
    expect(find.text('77.0 kg'), findsOneWidget);

    await tester.tapAt(chart.centerLeft + const Offset(20, 0));
    await tester.pumpAndSettle();
    expect(find.text('20 December'), findsOneWidget);
  });

  testWidgets('goes through the entries by screen reader', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpBook(tester, _page, book: _book());
    final node = tester.getSemantics(
      find.bySemanticsLabel('Past weights, drag to look back'),
    );
    expect(node.value, '78.4 kg, 20 December');

    tester.semantics.decrease(
      find.semantics.byLabel('Past weights, drag to look back'),
    );
    await tester.pumpAndSettle();

    expect(find.text('20 November'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('returns to the latest entry after a save', (tester) async {
    await pumpBook(tester, _page, book: _book());
    final chart = tester.getRect(find.byType(HistoryChart));
    await tester.tapAt(chart.centerLeft + const Offset(20, 0));
    await tester.pumpAndSettle();

    await tapLabel(tester, 'Save for today');

    expect(find.text('Today'), findsOneWidget);
    expect(find.text('1 November'), findsNothing);
  });

  testWidgets('returns to the latest entry when today is replaced', (
    tester,
  ) async {
    await pumpBook(tester, _page, book: WeightBook(entries: days(3, ago: 0)));
    final chart = tester.getRect(find.byType(HistoryChart));
    await tester.tapAt(chart.centerLeft + const Offset(20, 0));
    await tester.pumpAndSettle();

    await tapLabel(tester, '0.1 kg more');
    await tapLabel(tester, 'Save for today');

    expect(find.text('Today'), findsOneWidget);
  });

  testWidgets('has no change line with one entry', (tester) async {
    await pumpBook(tester, _page, book: WeightBook(entries: days(1)));

    expect(find.byType(HistoryChart), findsOneWidget);
    expect(find.textContaining('in 7 days'), findsNothing);
  });
}
