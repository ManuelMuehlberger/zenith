import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/features/home/greeting_header.dart';
import 'package:zenith/theme/zenith_tokens.dart';

import '../../helpers/dark.dart';
import '../../helpers/redesign_checks.dart';

void main() {
  GreetingHeader header(VoidCallback onProfile, {String name = 'Alex'}) =>
      GreetingHeader(
        greeting: 'Hey, $name',
        weekText: '1 of 3 workouts this week',
        initial: name[0],
        onProfile: onProfile,
      );

  testWidgets('the circle opens the profile and is a large target', (
    tester,
  ) async {
    var opened = 0;
    await pumpZ(tester, header(() => opened++));
    await tester.tap(find.bySemanticsLabel('Profile and settings'));

    expect(opened, 1);
    await expectAccessibleTargets(tester);
  });

  testWidgets('a name of 30 letters fits with large text', (tester) async {
    await expectFitsLargeText(
      tester,
      header(() {}, name: 'Bartholomewmaximiliankonstantin'),
    );
  });

  testWidgets('the circle is gold on the day of a full year', (tester) async {
    await pumpZ(
      tester,
      GreetingHeader(
        greeting: 'Hey',
        weekText: 'One year today, 151 workouts',
        initial: 'A',
        onProfile: () {},
        gold: true,
      ),
    );

    final gradients = tester
        .widgetList<Container>(find.byType(Container))
        .map((c) => (c.decoration as BoxDecoration?)?.gradient);
    expect(gradients, contains(ZColors.light.gold));
  });

  testWidgets('the circle keeps its light gold in dark', (tester) async {
    await pumpZ(
      tester,
      inDark(
        GreetingHeader(
          greeting: 'Hey',
          weekText: 'One year today, 151 workouts',
          initial: 'A',
          onProfile: () {},
          gold: true,
        ),
      ),
    );

    expect(groundsOf(tester, find.text('A')), ZColors.light.gold.colors);
    expectTextsRead(tester, find.bySemanticsLabel('Profile and settings'));
  });
}
