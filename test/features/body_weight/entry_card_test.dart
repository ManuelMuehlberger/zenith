import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/profile.dart';
import 'package:zenith/features/body_weight/body_weight_page.dart';
import 'package:zenith/features/body_weight/entry_card.dart';
import 'package:zenith/ui/training.dart';

import '../../helpers/dark.dart';
import '../../ui/training/parent.dart';
import 'body_weight_harness.dart';

const _page = BodyWeightPage();

void main() {
  testWidgets('steps with 0.1 lb and saves kg', (tester) async {
    final book = await pumpBook(
      tester,
      _page,
      book: WeightBook(entries: days(1), unit: WeightUnit.lb),
    );
    expect(onRuler('172.8 lb'), findsOneWidget);
    expect(
      tester.widget<ZRuler>(find.byType(ZRuler)).grid,
      const StepGrid(0.1),
    );

    await tapLabel(tester, '0.1 lb more');
    expect(onRuler('172.9 lb'), findsOneWidget);
    await tapLabel(tester, 'Save for today');

    expect(book.saved.single, closeTo(172.9 * 0.45359237, 1e-9));
    expect(find.bySemanticsLabel(RegExp('^Saved for today')), findsOneWidget);
    expect(onRuler('172.9 lb'), findsOneWidget);
  });

  for (final (kg, unit, label, shown) in [
    (300.0, WeightUnit.kg, '0.1 kg more', '300.0 kg'),
    (20.0, WeightUnit.kg, '0.1 kg less', '20.0 kg'),
    (299.4, WeightUnit.lb, '0.1 lb more', '660.0 lb'),
    (15.0, WeightUnit.lb, '0.1 lb less', '44.0 lb'),
  ]) {
    testWidgets('stops at $shown', (tester) async {
      await pumpBook(
        tester,
        _page,
        book: WeightBook(
          entries: days(1, kg: kg),
          unit: unit,
        ),
      );

      await tester.tap(find.bySemanticsLabel(label));
      await tester.pumpAndSettle();

      expect(onRuler(shown), findsOneWidget);
      expect(
        tester.getSemantics(find.bySemanticsLabel(label)),
        isSemantics(isButton: true, hasEnabledState: true, isEnabled: false),
      );
    });
  }

  testWidgets('repeats while held and ticks each step', (tester) async {
    var ticks = 0;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'HapticFeedback.vibrate') ticks++;
        return null;
      },
    );
    await pumpBook(tester, _page);

    final hold = await tester.startGesture(
      tester.getCenter(find.bySemanticsLabel('0.1 kg more')),
    );
    await tester.pump(const Duration(milliseconds: 700));
    await hold.up();
    await tester.pumpAndSettle();

    expect(onRuler('78.4 kg'), findsNothing);
    expect(ticks, greaterThan(1));
  });

  testWidgets('the number follows the ruler, Save takes where it stops', (
    tester,
  ) async {
    final book = await pumpBook(tester, _page);
    double shown() => double.parse(rollingText(tester).split(' ').first);

    await flickAndCatchRolling(tester);
    final between = shown();
    await tester.tap(find.bySemanticsLabel('Save for today'));
    await tester.pumpAndSettle();

    expect(book.saved.single, greaterThan(between));
    expect(
      onRuler('${book.saved.single.toStringAsFixed(1)} kg'),
      findsOneWidget,
    );
  });

  testWidgets('keeps the ruler away once today is saved', (tester) async {
    await pumpBook(tester, _page, book: WeightBook(entries: days(2, ago: 0)));
    expect(find.byType(ZRuler), findsNothing);
    expect(find.text('Save for today'), findsNothing);

    await tapLabel(tester, 'Change');
    await tester.drag(find.byType(ZRuler), const Offset(-60, 0));
    await tester.pumpAndSettle();

    expect(find.text('Save for today'), findsOneWidget);
    expect(onRuler('78.4 kg'), findsNothing);
  });

  testWidgets('the round buttons read on dark steel', (tester) async {
    await pumpBook(tester, inDark(_page), book: WeightBook(entries: days(3)));

    expectIconsRead(tester, find.byType(EntryCard));
  });
}
