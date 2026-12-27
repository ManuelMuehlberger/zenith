import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/exercise.dart';
import 'package:zenith/domain/profile.dart';
import 'package:zenith/features/plan/set_values.dart';
import 'package:zenith/ui/training.dart';

import '../../helpers/dark.dart';
import '../../helpers/redesign_checks.dart';

void main() {
  testWidgets('both can be turned where both are set here', (tester) async {
    final turned = <num>[];
    await pumpZ(
      tester,
      SetValues(
        kg: 60,
        reps: 8,
        equipment: Equipment.barbell,
        unit: WeightUnit.kg,
        onKg: turned.add,
        onCount: turned.add,
        onWeight: () {},
        onReps: () {},
      ),
    );

    await tester.drag(find.bySemanticsLabel('Weight'), const Offset(0, -48));
    await tester.pumpAndSettle();
    await tester.drag(find.bySemanticsLabel('Reps'), const Offset(0, -48));
    await tester.pumpAndSettle();

    expect(turned, [62.5, 9]);
    expect(find.byType(NumberField), findsNWidgets(2));
    await expectAccessibleTargets(tester);
  });

  testWidgets('what is not set here is flat, the range is a button', (
    tester,
  ) async {
    var range = 0;
    for (final dark in [false, true]) {
      await pumpZ(
        tester,
        inDark(
          SetValues(
            kg: 60,
            reps: 8,
            top: 12,
            equipment: Equipment.barbell,
            unit: WeightUnit.kg,
            onWeight: () {},
            onReps: () => range++,
          ),
          dark: dark,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(NumberField), findsNothing);
      expect(find.text('next time'), findsNWidgets(2));
      await tester.tap(find.bySemanticsLabel('8 to 12 reps next time'));
    }
    expect(range, 2);
    expect(find.bySemanticsLabel('60 kg next time'), findsOneWidget);
  });
}
