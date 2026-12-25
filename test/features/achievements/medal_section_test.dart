import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/features/achievements/achievement_data.dart';
import 'package:zenith/features/achievements/medal_section.dart';
import 'package:zenith/ui/medals.dart';

import '../../helpers/redesign_checks.dart';

const _reached = Award(
  kind: AwardKind.record,
  value: '60',
  unit: 'kg',
  caption: 'Incline dumbbell press with a long name',
  title: 'Incline dumbbell press, new best',
);
const _open = Award(
  kind: AwardKind.weeks,
  value: '7',
  unit: 'weeks',
  caption: '3 of 7',
  title: 'Seven weeks in a row',
  progress: 3 / 7,
  target: 7,
);

Widget _section(ValueChanged<Award> onOpen) => SingleChildScrollView(
  child: MedalSection(
    title: 'Records',
    awards: const [_reached, _reached, _reached, _open],
    onOpen: onOpen,
  ),
);

void main() {
  testWidgets('stands three in a row and opens reached ones', (tester) async {
    final opened = <Award>[];
    await pumpZ(tester, _section(opened.add));

    final tops = [
      for (final medal in find.byType(Medal).evaluate())
        tester.getTopLeft(find.byWidget(medal.widget).first).dy,
    ];
    expect(tops.toSet().length, lessThanOrEqualTo(2));
    await tester.tap(find.byType(Medal).first);
    expect(tester.widget<OpenMedal>(find.byType(OpenMedal)).stripes, 7);
    await tester.tap(find.text('3 of 7'));
    expect(opened, [_reached]);
    await expectAccessibleTargets(tester);
  });

  testWidgets('has two columns with large text', (tester) async {
    await expectFitsLargeText(tester, _section((_) {}));

    final first = tester.getCenter(find.byType(Medal).at(0));
    final third = tester.getCenter(find.byType(Medal).at(2));
    expect(third.dy, greaterThan(first.dy));
    expect(third.dx, first.dx);
  });

  testWidgets('shrinks the medals on a narrow screen', (tester) async {
    await pumpZ(tester, _section((_) {}), size: const Size(320, 700));

    expect(tester.takeException(), isNull);
  });
}
