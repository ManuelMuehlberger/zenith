import 'package:zenith/domain/exercise.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/profile.dart';
import 'package:zenith/ui/training.dart';

import '../helpers/redesign_checks.dart';
import 'training/parent.dart';

// Every component together: targets, labels, large text and reduced motion.
void main() {
  Widget every() {
    final parent = Parent(78.4);
    return SingleChildScrollView(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Column(
          children: [
            parent.wheel(max: 500),
            parent.ruler(),
            ZWeightPicker(
              equipment: Equipment.barbell,
              kg: 137.5,
              unit: WeightUnit.kg,
              onChanged: (_) {},
            ),
            ZWeightPicker(
              equipment: Equipment.barbell,
              kg: 135,
              unit: WeightUnit.lb,
              onChanged: (_) {},
            ),
            ZWeightPicker(
              equipment: Equipment.cable,
              kg: 20,
              unit: WeightUnit.kg,
              onChanged: (_) {},
            ),
            const BarbellView(kg: 260, unit: WeightUnit.kg),
            TickDial(
              share: 0.4,
              value: '18:00',
              caption: 'of 15 min',
              onTap: () {},
            ),
            const TickDial(share: 1, value: '54', caption: 'min average'),
            const ExerciseRail(
              mark: RailMark.current,
              number: 2,
              child: Text('Overhead press'),
            ),
          ],
        ),
      ),
    );
  }

  test('brings the grid of the wheel and the ruler', () {
    expect(const StepGrid(2.5).next(21, 1), 22.5);
  });

  testWidgets('has targets of 44 with labels', (tester) async {
    await pumpZ(tester, every());
    await expectAccessibleTargets(tester);
  });

  testWidgets('fits large text', (tester) async {
    await expectFitsLargeText(tester, every());
  });

  testWidgets('is still when the phone asks for less motion', (tester) async {
    await expectStillWhenCalm(tester, every());
  });
}
