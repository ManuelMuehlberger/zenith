import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/features/body_weight/body_weight_page.dart';
import 'package:zenith/features/body_weight/history_chart.dart';
import 'package:zenith/ui/training.dart';

import '../../helpers/redesign_checks.dart';
import 'body_weight_harness.dart';

final _day = DateTime(2026, 12, 18);

/// The page with the sheet for Friday 18 December, the first of three days.
Future<WeightBook> _open(
  WidgetTester tester, {
  Size size = referenceSize,
  double textScale = 1,
}) async {
  final book = await pumpBook(
    tester,
    const BodyWeightPage(),
    size: size,
    textScale: textScale,
  );
  final chart = tester.getRect(find.byType(HistoryChart));
  await tester.tapAt(chart.centerLeft + const Offset(20, 0));
  await tester.pumpAndSettle();
  await tester.tap(inHistory('Change'));
  await tester.pumpAndSettle();
  return book;
}

Finder _inSheet(Finder finder) =>
    find.descendant(of: find.byType(BottomSheet), matching: finder);

Future<void> _more(WidgetTester tester) async {
  await tester.tap(_inSheet(find.bySemanticsLabel('0.1 kg more')));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('says which day it is, and what it was before', (tester) async {
    await _open(tester);
    expect(find.text('Friday 18 December'), findsOneWidget);
    expect(find.textContaining('Before: '), findsNothing);

    await _more(tester);

    expect(find.text('Before: 78.2 kg'), findsOneWidget);
    expect(_inSheet(find.text('78.3 kg')), findsOneWidget);
  });

  testWidgets('changes nothing until it is saved', (tester) async {
    final book = await _open(tester);
    await _more(tester);
    expect(book.changed, isEmpty);

    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    await tester.pumpAndSettle();

    expect(book.changed, isEmpty);
    expect(inHistory('78.2 kg'), findsOneWidget);
  });

  testWidgets('saves the other weight, and Undo brings the old one back', (
    tester,
  ) async {
    final book = await _open(tester);
    await _more(tester);

    await tapLabel(tester, 'Save for Friday');

    expect(find.byType(BottomSheet), findsNothing);
    expect(book.changed.single.$1, _day);
    expect(book.changed.single.$2, closeTo(78.3, 1e-9));
    // The day stays chosen, with its new weight.
    expect(inHistory('78.3 kg'), findsOneWidget);
    expect(inHistory('Fri 18 Dec'), findsOneWidget);
    expect(find.text('Weight changed'), findsOneWidget);

    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(inHistory('78.2 kg'), findsOneWidget);
    await tester.pump(const Duration(seconds: 10));
  });

  testWidgets('an untouched weight is not written', (tester) async {
    final book = await _open(tester);

    await tapLabel(tester, 'Save for Friday');

    expect(find.byType(BottomSheet), findsNothing);
    expect(book.changed, isEmpty);
  });

  testWidgets('deletes the day, and Undo brings it back', (tester) async {
    final book = await _open(tester);

    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();

    expect(book.changed, [(_day, null)]);
    expect(book.entries, hasLength(2));
    expect(find.text('Weight deleted'), findsOneWidget);
    expect(inHistory('Fri 18 Dec'), findsNothing);

    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(book.entries, hasLength(3));
    await tester.pump(const Duration(seconds: 10));
  });

  testWidgets('stays open and says so when it fails', (tester) async {
    final book = await _open(tester)
      ..fails = true;
    await _more(tester);

    await tapLabel(tester, 'Save for Friday');

    expect(find.text("Couldn't save the body weight"), findsOneWidget);
    expect(_inSheet(find.byType(ZRuler)), findsOneWidget);
    expect(book.entries, hasLength(3));
    await tester.pump(const Duration(seconds: 10));
  });

  testWidgets('says so when the way back fails', (tester) async {
    final book = await _open(tester);
    await _more(tester);
    await tapLabel(tester, 'Save for Friday');

    book.fails = true;
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();

    expect(find.text("Couldn't undo"), findsOneWidget);
    await tester.pump(const Duration(seconds: 10));
  });

  testWidgets('has large enough, named targets', (tester) async {
    await _open(tester);

    await expectAccessibleTargets(tester);
  });

  testWidgets('fits 360 wide at 200% text', (tester) async {
    await _open(tester, size: const Size(360, 780), textScale: 2);

    expect(tester.takeException(), isNull);
    expect(find.text('Delete'), findsOneWidget);
  });

  testWidgets('today opens its own card instead', (tester) async {
    await pumpBook(
      tester,
      const BodyWeightPage(),
      book: WeightBook(entries: days(3, ago: 0)),
    );
    final chart = tester.getRect(find.byType(HistoryChart));
    await tester.tapAt(chart.centerRight - const Offset(20, 0));
    await tester.pumpAndSettle();

    await tester.tap(inHistory('Change'));
    await tester.pumpAndSettle();

    expect(find.byType(BottomSheet), findsNothing);
    expect(find.text('Save for today'), findsOneWidget);
  });
}
