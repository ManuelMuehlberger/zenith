import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/profile.dart';
import 'package:zenith/ui/training.dart';

import '../../helpers/redesign_checks.dart';

const lbInKg = 0.45359237;

void main() {
  group('barbell', () {
    testWidgets('a plate adds a pair, the bar takes the outer pair off', (
      tester,
    ) async {
      var kg = 60.0;
      await pumpZ(
        tester,
        StatefulBuilder(
          builder: (context, setState) => BarbellPicker(
            kg: kg,
            unit: WeightUnit.kg,
            onChanged: (next) => setState(() => kg = next),
          ),
        ),
      );
      final bar = find.bySemanticsLabel('Take the outer plates off');

      await tester.tap(find.text('5'));
      await tester.pump();
      expect(tester.hasRunningAnimations, isTrue);
      await tester.pumpAndSettle();
      expect(kg, 70);
      await tester.tapAt(tester.getTopLeft(find.byType(BarbellPicker)));
      await tester.pumpAndSettle();
      expect(kg, 20);
      expect(bar, findsOneWidget);
    });

    testWidgets('counts in pounds and stops when the bar is full', (
      tester,
    ) async {
      final values = <double>[];
      await pumpZ(
        tester,
        Column(
          children: [
            BarbellPicker(
              kg: 135 * lbInKg,
              unit: WeightUnit.lb,
              onChanged: values.add,
            ),
            BarbellPicker(kg: 260, unit: WeightUnit.kg, onChanged: values.add),
          ],
        ),
      );

      await tester.tap(find.text('45'));
      await tester.tap(find.text('1.25'));

      expect(values.single, closeTo(225 * lbInKg, 1e-9));
    });

    testWidgets('goes on from what is on the bar', (tester) async {
      final values = <double>[];
      await pumpZ(
        tester,
        BarbellPicker(kg: 60, unit: WeightUnit.lb, onChanged: values.add),
      );

      // 132.5 lb is written, 130 is on the bar.
      await tester.tap(find.text('25'));
      await tester.tapAt(tester.getTopLeft(find.byType(BarbellPicker)));

      expect(values.first, closeTo(180 * lbInKg, 1e-9));
      expect(values.last, lessThan(130 * lbInKg));
    });

    testWidgets('drops nothing when the phone asks for less motion', (
      tester,
    ) async {
      var kg = 20.0;
      await pumpZ(
        tester,
        StatefulBuilder(
          builder: (context, setState) => BarbellPicker(
            kg: kg,
            unit: WeightUnit.kg,
            onChanged: (next) => setState(() => kg = next),
          ),
        ),
        calm: true,
      );

      await tester.tap(find.text('20'));
      await tester.pump();

      expect(kg, 60);
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('the picture is 96 high and silent', (tester) async {
      final semantics = tester.ensureSemantics();
      await pumpZ(tester, const BarbellView(kg: 62.5, unit: WeightUnit.kg));

      expect(tester.getSize(find.byType(BarbellView)).height, 96);
      expect(find.bySemanticsLabel(RegExp('kg')), findsNothing);
      semantics.dispose();
    });
  });

  testWidgets('a plate works from the keyboard', (tester) async {
    final values = <double>[];
    await pumpZ(
      tester,
      BarbellPicker(kg: 20, unit: WeightUnit.kg, onChanged: values.add),
    );

    // The empty bar cannot be focused, so the first stop is the first plate.
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();

    expect(values, [60]);
  });
}
