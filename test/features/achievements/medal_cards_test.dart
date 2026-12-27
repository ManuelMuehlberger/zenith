import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/theme/palettes.dart';
import 'package:zenith/ui/awards.dart';
import 'package:zenith/features/achievements/medal_cards.dart';
import 'package:zenith/ui/medals.dart';

import '../../helpers/dark.dart';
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
    expect(gradient.colors, MedalTones.light.steelGround);
    await tester.tap(
      find.bySemanticsLabel('Newest medal, 25 workouts, Wed 14 Oct'),
    );
    expect(opened, 1);
  });

  testWidgets('a card says below its title what the kind is for', (
    tester,
  ) async {
    await pumpZ(
      tester,
      SingleChildScrollView(
        child: KindCard(
          title: AwardKind.bodyWeight.title,
          note: AwardKind.bodyWeight.note,
          awards: [_award],
          onOpen: (_) {},
          all: 4,
          onAll: () {},
        ),
      ),
      size: const Size(360, 780),
    );
    final title = find.text('Lifts and your body weight');
    final note = find.text('Your heaviest lift, compared with what you weigh');
    expect(
      tester.getTopLeft(note).dy,
      greaterThan(tester.getTopLeft(title).dy),
    );
    // On one line beside "All 4".
    expect(tester.getSize(title).height, lessThan(30));
    expect(
      tester.getCenter(find.text('All 4')).dy,
      closeTo(tester.getCenter(title).dy, 4),
    );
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

  testWidgets('the words read on every medal ground in dark', (tester) async {
    for (final look in [
      MedalLook.newBest('62.5', count: 8),
      MedalLook.weeks(3),
      MedalLook.lifted('100', step: 1),
    ]) {
      final award = Award(
        kind: AwardKind.workouts,
        title: 'A medal',
        value: '25',
        caption: '14 Oct',
        line: 'Wed 14 Oct',
        look: look,
      );
      await pumpZ(tester, inDark(NewestCard(award: award, onOpen: () {})));

      expect(
        groundsOf(tester, find.text('A medal')),
        look.ground.colorsIn(MedalTones.dark),
      );
      expectTextsRead(tester, find.byType(NewestCard));
    }
  });
}
