import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/exercise.dart';
import 'package:zenith/domain/profile.dart';
import 'package:zenith/theme/palettes.dart';
import 'package:zenith/ui/training.dart';

import '../../helpers/redesign_checks.dart';

const lbInKg = 0.45359237;

ZWeightPicker _bar({
  required double kg,
  required WeightUnit unit,
  required ValueChanged<double> onChanged,
}) => ZWeightPicker(
  equipment: Equipment.barbell,
  kg: kg,
  unit: unit,
  onChanged: onChanged,
);

void main() {
  group('barbell', () {
    testWidgets('a plate adds a pair, the bar takes the outer pair off', (
      tester,
    ) async {
      var kg = 60.0;
      await pumpZ(
        tester,
        StatefulBuilder(
          builder: (context, setState) => _bar(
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
      // Nothing keeps the plates here, so 70 is one plate of 25 on each side.
      await tester.tap(bar);
      await tester.pumpAndSettle();
      expect(kg, 20);
    });

    testWidgets('counts in pounds', (tester) async {
      final values = <double>[];
      await pumpZ(
        tester,
        _bar(kg: 135 * lbInKg, unit: WeightUnit.lb, onChanged: values.add),
      );

      await tester.tap(find.text('45'));

      expect(values.single, closeTo(225 * lbInKg, 1e-9));
    });

    testWidgets('goes on from what is on the bar', (tester) async {
      final values = <double>[];
      await pumpZ(
        tester,
        _bar(kg: 60, unit: WeightUnit.lb, onChanged: values.add),
      );

      // 132.5 lb is written, 130 is on the bar.
      await tester.tap(find.text('25'));

      expect(values.single, closeTo(180 * lbInKg, 1e-9));
    });

    testWidgets('drops nothing when the phone asks for less motion', (
      tester,
    ) async {
      var kg = 20.0;
      await pumpZ(
        tester,
        StatefulBuilder(
          builder: (context, setState) => _bar(
            kg: kg,
            unit: WeightUnit.kg,
            onChanged: (next) => setState(() => kg = next),
          ),
        ),
        calm: true,
      );

      await tester.tap(find.text('20'));
      await tester.pump();
      // The layout asks for one more frame, a movement would go on.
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

  testWidgets('the picture draws 15 kg between 20 and 10', (tester) async {
    Future<List<(double, int)>> plates(double kg) async {
      await pumpZ(tester, BarbellView(kg: kg, unit: WeightUnit.kg));
      final painter = tester
          .widget<CustomPaint>(
            find.descendant(
              of: find.byType(BarbellView),
              matching: find.byType(CustomPaint),
            ),
          )
          .painter!;
      final canvas = TestRecordingCanvas();
      painter.paint(canvas, const Size(360, 96));
      return [
        for (final call in canvas.invocations)
          if (call.invocation.memberName == #drawRRect)
            if (call.invocation.positionalArguments case [
              final RRect shape,
              final Paint paint,
            ] when paint.shader == null)
              (shape.height, paint.color.toARGB32()),
      ];
    }

    // One plate on each end.
    final large = PlatePalette.viewAccent.toARGB32();
    final small = PlatePalette.viewSmall.toARGB32();
    expect(await plates(50), List.filled(2, (86.0, large)));
    expect(await plates(30), List.filled(2, (58.0, small)));
  });

  testWidgets('a plate works from the keyboard', (tester) async {
    final values = <double>[];
    await pumpZ(
      tester,
      _bar(kg: 20, unit: WeightUnit.kg, onChanged: values.add),
    );

    // The empty bar cannot be focused, so the first stop is the first plate.
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();

    expect(values, [70]);
  });
}
