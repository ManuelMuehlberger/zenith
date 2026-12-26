import 'dart:async';
import 'dart:ui' show AppLifecycleState;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/domain/profile.dart';
import 'package:zenith/features/body_weight/body_weight_page.dart';
import 'package:zenith/features/body_weight/entry_card.dart';
import 'package:zenith/features/body_weight/history_card.dart';
import 'package:zenith/features/body_weight/history_chart.dart';
import 'package:zenith/ui/training.dart';

import '../../helpers/redesign_checks.dart';
import 'body_weight_harness.dart';

const _page = BodyWeightPage();

void main() {
  testWidgets('shows the latest weight, the change and the history', (
    tester,
  ) async {
    final stores = SampleStores(now: () => DateTime(2026, 12, 22, 18));
    await pumpZ(tester, _page, stores: stores);
    await tester.pumpAndSettle();
    await tapLabel(tester, 'Timeframe, now 7 days. Change it');
    await tapLabel(tester, '4 weeks');

    expect(onRuler('78.4 kg'), findsOneWidget);
    expect(find.text('+0.7 kg'), findsOneWidget);
    expect(find.text('in 4 weeks'), findsOneWidget);
    expect(find.text('Sun 20 Dec'), findsOneWidget);
    expect(find.text('Save for today'), findsOneWidget);
  });

  testWidgets('the graph takes the room above the ruler', (tester) async {
    await pumpBook(tester, _page, size: const Size(390, 844));
    final graph = tester.getSize(find.byType(HistoryChart)).height;
    final entry = tester.getRect(find.byType(EntryCard));

    expect(graph, greaterThan(250));
    expect(entry.bottom, 844 - 20);
    expect(tester.getRect(find.byType(HistoryCard)).bottom, entry.top - 10);

    // Without that room it keeps its least height, and the page scrolls.
    await pumpBook(tester, _page, size: const Size(390, 500));
    expect(tester.getSize(find.byType(HistoryChart)).height, 148);
  });

  testWidgets('starts at 70 kg with the ruler alone', (tester) async {
    final book = await pumpBook(tester, _page, book: WeightBook());

    expect(onRuler('70.0 kg'), findsOneWidget);
    expect(find.byType(HistoryCard), findsNothing);

    await tapLabel(tester, 'Save for today');

    expect(book.saved, [70]);
    expect(find.byType(HistoryCard), findsOneWidget);
    expect(inHistory('Today'), findsOneWidget);
  });

  testWidgets('keeps one entry when saved twice on one day', (tester) async {
    final book = await pumpBook(tester, _page);

    await tapLabel(tester, '0.1 kg more');
    await tapLabel(tester, 'Save for today');
    expect(find.bySemanticsLabel(RegExp('^Saved for today')), findsOneWidget);
    expect(find.text('Save for today'), findsNothing);

    await tapLabel(tester, 'Change');
    await tapLabel(tester, '0.1 kg more');
    await tapLabel(tester, 'Save for today');

    expect(book.entries, hasLength(4));
    expect(book.entries.last.kg, closeTo(78.6, 1e-9));
    expect(onRuler('78.6 kg'), findsOneWidget);
  });

  testWidgets('saves an untouched weight as it is stored', (tester) async {
    final book = await pumpBook(
      tester,
      _page,
      book: WeightBook(entries: days(1, kg: 78.43)),
    );

    await tapLabel(tester, 'Save for today');

    expect(book.saved, [78.43]);
  });

  testWidgets('saves once on a double tap', (tester) async {
    final book = WeightBook(entries: days(3))..gate = Completer();
    await pumpBook(tester, _page, book: book);

    await tester.tap(find.text('Save for today'));
    await tester.tap(find.text('Save for today'));
    book.gate!.complete();
    await tester.pumpAndSettle();

    expect(book.saved, hasLength(1));
  });

  testWidgets('keeps the weight and says so when saving fails', (tester) async {
    final book = WeightBook(entries: days(3))..fails = true;
    await pumpBook(tester, _page, book: book);
    await tapLabel(tester, '0.1 kg more');

    await tapLabel(tester, 'Save for today');

    expect(find.text("Couldn't save the body weight"), findsOneWidget);
    expect(onRuler('78.5 kg'), findsOneWidget);
    // The note leaves the button free for another try.
    expect(
      tester.getRect(find.text("Couldn't save the body weight")).bottom,
      lessThan(tester.getRect(find.byType(EntryCard)).top),
    );

    book.fails = false;
    await tapLabel(tester, 'Save for today');
    expect(book.entries.last.kg, closeTo(78.5, 1e-9));
    await tester.pump(const Duration(seconds: 5));
  });

  for (final fails in [false, true]) {
    testWidgets('can be left while saving, failing: $fails', (tester) async {
      final book = WeightBook(entries: days(3))
        ..gate = Completer()
        ..fails = fails;
      await pumpBook(tester, const SizedBox(), book: book);
      final navigator = tester.state<NavigatorState>(find.byType(Navigator));
      unawaited(navigator.push(MaterialPageRoute<void>(builder: (_) => _page)));
      await tester.pumpAndSettle();
      await tapLabel(tester, '0.1 kg more');
      await tester.tap(find.text('Save for today'));

      navigator.pop();
      await tester.pumpAndSettle();
      book.gate!.complete();
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(book.entries, hasLength(fails ? 3 : 4));
    });
  }

  testWidgets('offers to save again after midnight', (tester) async {
    final book = WeightBook(entries: days(2, ago: 0))
      ..today = DateTime(2026, 12, 22, 23, 59);
    await pumpBook(tester, _page, book: book);
    expect(find.bySemanticsLabel(RegExp('^Saved for today')), findsOneWidget);

    book.today = DateTime(2026, 12, 23);
    await tester.pump(const Duration(minutes: 1));

    expect(find.text('Save for today'), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.text('Yesterday'), findsOneWidget);
  });

  testWidgets('looks at the day again after sleeping', (tester) async {
    final book = await pumpBook(
      tester,
      _page,
      book: WeightBook(entries: days(2, ago: 0)),
    );

    book.today = DateTime(2026, 12, 24);
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pumpAndSettle();

    expect(find.text('Save for today'), findsOneWidget);
    expect(find.text('Sun 20 Dec'), findsNothing);
    expect(inHistory('Tue 22 Dec'), findsOneWidget);
  });

  testWidgets('reads once per change, not while the ruler turns', (
    tester,
  ) async {
    final book = await pumpBook(tester, _page);
    final reads = book.reads;

    await tester.drag(find.byType(ZRuler), const Offset(-120, 0));
    await tester.pumpAndSettle();
    await tapLabel(tester, '0.1 kg less');

    expect(book.reads, reads);
    expect(onRuler('78.4 kg'), findsNothing);
  });

  testWidgets('draws 500 entries and scrolls', (tester) async {
    await pumpBook(
      tester,
      _page,
      book: WeightBook(entries: days(500)),
      size: const Size(390, 500),
    );

    await tester.drag(find.byType(Scrollable).first, const Offset(0, -400));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.byType(HistoryCard), findsOneWidget);
  });

  testWidgets('follows the timeframe of the other pages', (tester) async {
    await pumpBook(tester, _page, book: WeightBook(entries: days(40)));

    await tapLabel(tester, 'Timeframe, now 7 days. Change it');
    await tapLabel(tester, '6 months');

    expect(find.textContaining('since November'), findsOneWidget);
  });

  testWidgets('has large enough, named targets', (tester) async {
    await pumpBook(tester, _page);

    await expectAccessibleTargets(tester);
  });

  for (final unit in ['kg', 'lb']) {
    testWidgets('fits 360 wide at 200% text in $unit', (tester) async {
      final book = WeightBook(
        entries: days(100, kg: 299),
        unit: unit == 'lb' ? WeightUnit.lb : WeightUnit.kg,
      );
      await pumpBook(
        tester,
        _page,
        book: book,
        size: const Size(360, 780),
        textScale: 2,
      );
      expect(tester.takeException(), isNull);
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -700));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('shows the end state with reduced motion', (tester) async {
    await pumpBook(tester, _page, calm: true);

    await tester.tap(find.bySemanticsLabel('0.1 kg more'));
    await tester.pump();

    expect(tester.hasRunningAnimations, isFalse);
    expect(onRuler('78.5 kg'), findsOneWidget);
  });
}
