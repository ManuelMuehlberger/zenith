import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/profile.dart';
import 'package:zenith/ui/training.dart';

import '../../helpers/redesign_checks.dart';

void main() {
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
    expect(tester.takeException(), isNull);
  });
}
