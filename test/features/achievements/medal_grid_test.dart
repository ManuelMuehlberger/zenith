import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/features/achievements/achievement_data.dart';
import 'package:zenith/features/achievements/medal_grid.dart';
import 'package:zenith/ui/medals.dart';

import '../../helpers/redesign_checks.dart';

final _reached = Award(
  kind: AwardKind.record,
  title: 'Incline dumbbell press with a long name',
  value: '60',
  caption: 'Incline dumbbell press with a long name',
  detail: 'Yesterday',
  look: MedalLook.newBest('60', count: 3),
);
const _open = Award(
  kind: AwardKind.weeks,
  title: '7 weeks in a row',
  value: '7',
  unit: 'weeks',
  caption: '3 of 7',
  progress: 3 / 7,
  stripes: 7,
);

Widget _grid(ValueChanged<Award> onOpen) => SingleChildScrollView(
  child: MedalGrid(
    awards: [_reached, _reached, _reached, _open],
    onOpen: onOpen,
  ),
);

void main() {
  testWidgets('stands three in a row and opens reached ones', (tester) async {
    final opened = <Award>[];
    await pumpZ(tester, _grid(opened.add));

    final third = tester.getCenter(find.byType(Medal).at(2));
    expect(third.dy, tester.getCenter(find.byType(Medal).at(0)).dy);
    await tester.tap(find.byType(Medal).first);
    await tester.tap(find.text('3 of 7'));
    expect(opened, [_reached]);
    expect(
      find.bySemanticsLabel('Next, 7 weeks in a row, 3 of 7'),
      findsOneWidget,
    );
    await expectAccessibleTargets(tester);
  });

  testWidgets('has two columns with large text', (tester) async {
    await expectFitsLargeText(tester, _grid((_) {}));

    final first = tester.getCenter(find.byType(Medal).at(0));
    final third = tester.getCenter(find.byType(Medal).at(2));
    expect(third.dy, greaterThan(first.dy));
    expect(third.dx, first.dx);
  });
}
