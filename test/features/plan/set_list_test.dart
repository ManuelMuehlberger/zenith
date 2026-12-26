import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/features/plan/set_list.dart';

import '../../helpers/redesign_checks.dart';

const _row = (mark: Text('mark'), reps: Text('reps'), weight: Text('kg'));

void main() {
  Future<void> show(
    WidgetTester tester, {
    int count = 2,
    bool large = false,
    Size size = referenceSize,
    VoidCallback? onAdd,
  }) => pumpZ(
    tester,
    SingleChildScrollView(
      child: SetList(
        [for (var i = 0; i < count; i++) _row],
        large: large,
        onAdd: onAdd,
      ),
    ),
    size: size,
  );

  testWidgets('each set is a row, with "Add a set" below', (tester) async {
    var added = 0;
    await show(tester, onAdd: () => added++);

    expect(find.text('mark'), findsNWidgets(2));
    await tester.tap(find.text('Add a set'));
    expect(added, 1);
    expect(
      tester.getCenter(find.text('reps').first).dy,
      tester.getCenter(find.text('kg').first).dy,
    );
    await expectAccessibleTargets(tester);
  });

  testWidgets('many sets scroll above "Add a set"', (tester) async {
    await show(tester, count: 9);

    expect(tester.getSize(find.byType(SetList)).height, lessThan(380));
  });

  testWidgets('narrow and large rows put the values below each other', (
    tester,
  ) async {
    for (final large in [false, true]) {
      await show(
        tester,
        large: large,
        size: large ? referenceSize : const Size(300, 700),
      );

      expect(
        tester.getCenter(find.text('kg').first).dy,
        greaterThan(tester.getCenter(find.text('reps').first).dy),
      );
    }
  });
}
