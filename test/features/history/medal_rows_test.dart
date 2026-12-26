import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/features/history/medal_rows.dart';
import 'package:zenith/theme/palettes.dart';
import 'package:zenith/ui/awards.dart';
import 'package:zenith/ui/medals.dart';

import '../../helpers/dark.dart';
import '../../helpers/medals.dart';
import '../../helpers/redesign_checks.dart';
import 'history_harness.dart';

void main() {
  forgetMedalsAfterEach();

  final stores = sampleStores();
  final done = december(stores, 16).exercises.first;
  final best = MedalLook.newBest('62.5', count: 2);
  final body = Award(
    kind: AwardKind.bodyWeight,
    title: 'Your body weight',
    value: '1×',
    caption: 'Bench press',
    look: MedalLook.bodyWeight(4),
  );

  MedalRow row(
    ExerciseMedals medals, {
    bool small = false,
    VoidCallback? onTap,
  }) => MedalRow(
    done,
    medals: medals,
    lifted: '4 × 8, 60 kg',
    small: small,
    onTap: onTap ?? () {},
  );

  testWidgets('a new best has a pill and a tap', (tester) async {
    var taps = 0;
    await pumpCard(tester, row((best: best, body: null), onTap: () => taps++));

    expect(find.text('New best'), findsOneWidget);
    expect(tester.getSize(find.byType(MedalRow)).height, 112);
    expect(tester.getSize(find.byType(Medal)).width, 92);
    await tap(tester, 'Correct Bench press, 4 × 8, 60 kg');
    expect(taps, 1);
    await expectAccessibleTargets(tester);
  });

  testWidgets('a body weight medal alone names itself', (tester) async {
    await pumpCard(tester, row((best: null, body: body)));

    expect(find.text('Your body weight'), findsOneWidget);
    expect(find.text('New best'), findsNothing);
  });

  testWidgets('of two medals the body weight one is in front', (tester) async {
    await pumpCard(tester, row((best: best, body: body)));

    final medals = find.byType(Medal);
    expect(tester.widget<Medal>(medals.last).look, body.look);
    expect(
      tester.getTopLeft(medals.last).dx - tester.getTopLeft(medals.first).dx,
      20,
    );
  });

  testWidgets('a low row says the new best in its line', (tester) async {
    await pumpCard(tester, row((best: best, body: null), small: true));

    expect(find.text('New best, 4 × 8, 60 kg'), findsOneWidget);
    expect(tester.getSize(find.byType(MedalRow)).height, 80);
    expect(tester.getSize(find.byType(Medal)).width, 68);
  });

  testWidgets('large text puts the medal below', (tester) async {
    await pumpCard(
      tester,
      row((best: best, body: body)),
      textScale: 2,
      width: 320,
    );

    expect(
      tester.getTopLeft(find.byType(Medal).first).dy,
      greaterThan(tester.getBottomLeft(find.text('New best')).dy),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('tiles stand two in a line, one alone takes it all', (
    tester,
  ) async {
    Award award(AwardKind kind, String value, String unit, MedalLook look) =>
        Award(
          kind: kind,
          title: '$value $unit',
          value: value,
          unit: unit,
          caption: '',
          look: look,
        );
    final weeks = award(
      AwardKind.weeks,
      '3',
      'weeks in a row',
      MedalLook.weeks(3),
    );
    final workouts = award(
      AwardKind.workouts,
      '50',
      'workouts',
      MedalLook.workouts(50),
    );
    final lifted = award(
      AwardKind.lifted,
      '100',
      'tonnes',
      MedalLook.lifted('100', step: 2),
    );
    Award? opened;

    await pumpCard(
      tester,
      MedalTiles(
        awards: [weeks, workouts, lifted],
        onOpen: (award) => opened = award,
      ),
    );

    expect(find.text('weeks'), findsOneWidget);
    Size size(Award award) =>
        tester.getSize(find.bySemanticsLabel('Medal, ${award.title}'));
    expect(size(weeks).width, size(workouts).width);
    expect(size(lifted).width, greaterThan(2 * size(weeks).width));
    await tap(tester, 'Medal, 50 workouts');
    expect(opened, workouts);

    await pumpCard(
      tester,
      MedalTiles(awards: [weeks, workouts], onOpen: (_) {}),
      textScale: 2,
      width: 360,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('the ground of the medals follows the appearance', (
    tester,
  ) async {
    await pumpCard(tester, inDark(row((best: best, body: null))));

    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is DecoratedBox &&
            widget.decoration ==
                medalGround(best.ground, 20, tones: MedalTones.dark),
      ),
      findsOneWidget,
    );
    expectTextsRead(tester, find.byType(MedalRow));
  });
}
