import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/features/achievements/achievement_data.dart';
import 'package:zenith/features/achievements/medal_cards.dart';
import 'package:zenith/ui/medals.dart';

import '../../helpers/redesign_checks.dart';

final _award = Award(
  kind: AwardKind.workouts,
  title: '25 workouts',
  value: '25',
  caption: '14 Oct',
  line: 'Wed 14 Oct',
  look: MedalLook.workouts(25),
);

void main() {
  testWidgets('the newest card has the ground of its medal', (tester) async {
    var opened = 0;
    await pumpZ(tester, NewestCard(award: _award, onOpen: () => opened++));

    final box = tester.widget<Container>(find.byType(Container).first);
    final gradient = (box.decoration! as BoxDecoration).gradient!;
    expect(gradient.colors, MedalGround.steel.colors);
    await tester.tap(
      find.bySemanticsLabel('Newest medal, 25 workouts, Wed 14 Oct'),
    );
    expect(opened, 1);
  });

  testWidgets('a card offers all only with a number', (tester) async {
    var all = 0;
    Widget card(int? count) => KindCard(
      title: 'Workouts',
      awards: [_award],
      onOpen: (_) {},
      all: count,
      onAll: () => all++,
    );
    await pumpZ(tester, card(null));
    expect(find.textContaining('All'), findsNothing);

    await pumpZ(tester, card(12));
    await tester.tap(find.text('All 12'));

    expect(all, 1);
    await expectAccessibleTargets(tester);
  });
}
