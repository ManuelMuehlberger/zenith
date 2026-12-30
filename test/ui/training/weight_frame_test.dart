import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/exercise.dart';
import 'package:zenith/domain/profile.dart';
import 'package:zenith/domain/wording.dart';
import 'package:zenith/theme/zenith_tokens.dart';
import 'package:zenith/ui/training.dart';

import '../../helpers/redesign_checks.dart';

void main() {
  test('a weight stays within what can be entered', () {
    expect(kgOfShown(1, Equipment.barbell, WeightUnit.kg), 5);
    expect(kgOfShown(2000, Equipment.cable, WeightUnit.kg), 999);
  });

  testWidgets('minus and plus go by the equipment, "Done" closes', (
    tester,
  ) async {
    final changed = <double>[];
    var stepped = 0;
    var done = 0;
    await pumpZ(
      tester,
      ZWeightFrame(
        equipment: Equipment.machine,
        kg: 40,
        unit: WeightUnit.kg,
        onChanged: changed.add,
        onStep: () => stepped++,
        onDone: () => done++,
        picker: (room) => const SizedBox(height: 100),
      ),
    );

    await tester.tap(find.bySemanticsLabel('More weight'));
    await tester.tap(find.bySemanticsLabel('Less weight'));
    await tester.tap(find.text('Done'));

    expect(changed, [45, 35]);
    expect(stepped, 2);
    expect(done, 1);
    await expectAccessibleTargets(tester);
  });

  testWidgets('minus and plus in pounds hand on kg', (tester) async {
    final changed = <double>[];
    await pumpZ(
      tester,
      ZWeightFrame(
        equipment: Equipment.machine,
        kg: 80 / weightIn(1, WeightUnit.lb),
        unit: WeightUnit.lb,
        onChanged: changed.add,
        onDone: () {},
        picker: (room) => const SizedBox(height: 100),
      ),
    );

    await tester.tap(find.bySemanticsLabel('More weight'));
    await tester.tap(find.bySemanticsLabel('Less weight'));

    expect(changed.first, closeTo(85 / weightIn(1, WeightUnit.lb), 1e-9));
    expect(changed.last, closeTo(75 / weightIn(1, WeightUnit.lb), 1e-9));
  });

  testWidgets('a picker frame scrolls, its buttons stay', (tester) async {
    final rooms = <double>[];
    var more = 0;
    await pumpZ(
      tester,
      SizedBox(
        height: 260,
        child: ZPickerFrame(
          lessLabel: 'Lower level',
          moreLabel: 'Higher level',
          onLess: null,
          onMore: () => more++,
          onDone: () {},
          picker: (room) {
            rooms.add(room);
            return const SizedBox(height: 400);
          },
        ),
      ),
    );

    await tester.tap(find.bySemanticsLabel('Higher level'));
    await tester.tap(find.bySemanticsLabel('Lower level'), warnIfMissed: false);

    expect(more, 1);
    expect(rooms.last, 260 - 16 - ZSize.button);
    expect(find.text('Done').hitTestable(), findsOneWidget);
  });
}
