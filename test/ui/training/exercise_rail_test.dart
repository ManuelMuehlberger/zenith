import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/ui/training.dart';

import '../../helpers/redesign_checks.dart';

void main() {
  testWidgets('the rail puts its child 52 from the left', (tester) async {
    await pumpZ(
      tester,
      Column(
        children: [
          for (final mark in RailMark.values)
            ExerciseRail(
              mark: mark,
              first: mark == RailMark.values.first,
              last: mark == RailMark.values.last,
              restShare: mark == RailMark.none ? 1 : null,
              onDark: mark == RailMark.open,
              number: mark == RailMark.open ? 3 : null,
              markAt: mark == RailMark.add ? 10 : null,
              child: SizedBox(height: 56, child: Text(mark.name)),
            ),
        ],
      ),
    );

    for (final row in find.byType(ExerciseRail).evaluate()) {
      final rail = find.byWidget(row.widget);
      final text = find.descendant(of: rail, matching: find.byType(Text));
      expect(tester.getTopLeft(text).dx, tester.getTopLeft(rail).dx + 52);
    }
  });
}
