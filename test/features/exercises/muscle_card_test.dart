import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/exercise.dart';
import 'package:zenith/domain/muscle.dart';
import 'package:zenith/features/exercises/muscle_card.dart';
import 'package:zenith/ui/figure.dart';

import '../../helpers/dark.dart';
import '../../helpers/redesign_checks.dart';

MuscleCard _card(List<Muscle> helpers) =>
    MuscleCard(main: Muscle.chest, helpers: helpers, shape: FigureShape.male);

void main() {
  testWidgets('both figures are read once, with their content', (tester) async {
    await pumpZ(tester, _card(const [Muscle.triceps, Muscle.shoulders]));

    expect(find.byType(BodyFigure), findsNWidgets(2));
    expect(
      find.bySemanticsLabel(
        'Chest: Main. Shoulders, Triceps: Helps, counts half',
      ),
      findsOneWidget,
    );
  });

  testWidgets('names the helping muscles in the order of the groups', (
    tester,
  ) async {
    await pumpZ(tester, _card(const [Muscle.triceps, Muscle.shoulders]));
    expect(find.text('Chest'), findsOneWidget);
    expect(find.text('with shoulders and triceps'), findsOneWidget);

    await pumpZ(tester, _card(const [Muscle.core]));
    expect(find.text('with core'), findsOneWidget);

    await pumpZ(
      tester,
      _card(const [Muscle.core, Muscle.triceps, Muscle.shoulders]),
    );
    expect(find.text('with shoulders, triceps and core'), findsOneWidget);

    await pumpZ(tester, _card(const []));
    expect(find.textContaining('with '), findsNothing);
    expect(find.bySemanticsLabel('Chest: Main'), findsOneWidget);
  });

  testWidgets('the figures shrink in a narrow card, large text has room', (
    tester,
  ) async {
    final card = _card(const [Muscle.triceps, Muscle.shoulders]);
    await pumpZ(tester, SizedBox(width: 230, child: card));
    expect(tester.takeException(), isNull);
    expect(tester.getRect(find.byType(BodyFigure).last).width, lessThan(102));

    await expectFitsLargeText(tester, SingleChildScrollView(child: card));
  });

  testWidgets('the equipment stands below the figures', (tester) async {
    const card = MuscleCard(
      main: Muscle.chest,
      helpers: [],
      shape: FigureShape.male,
      equipment: Equipment.cable,
    );
    await pumpZ(tester, card);

    expect(
      tester.getTopLeft(find.text('Cable')).dy,
      greaterThan(tester.getBottomLeft(find.byType(BodyFigure).first).dy),
    );
    await expectFitsLargeText(tester, const SingleChildScrollView(child: card));
  });

  testWidgets('its words read well in dark', (tester) async {
    await pumpZ(tester, inDark(_card(const [Muscle.triceps])));

    expectTextsRead(tester, find.byType(MuscleCard));
  });

  const pulldown = MuscleCard(
    main: Muscle.back,
    helpers: [Muscle.biceps],
    parts: {Muscle.back: MusclePart.lats},
    alsoWorks: [MusclePart.middleBack],
    shape: FigureShape.male,
  );

  testWidgets('names the part, then the muscle and what else works', (
    tester,
  ) async {
    await pumpZ(tester, pulldown);

    expect(find.text('Lats'), findsOneWidget);
    expect(find.text('Back, with middle back and biceps'), findsOneWidget);
    expect(
      find.bySemanticsLabel(
        'Lats: Main. Also Middle back. Biceps: Helps, counts half',
      ),
      findsOneWidget,
    );
    final figure = tester.widget<BodyFigure>(find.byType(BodyFigure).first);
    expect(figure.partTones, {
      MusclePart.middleBack: MuscleTone.helper,
      MusclePart.lats: MuscleTone.main,
    });
    await expectFitsLargeText(
      tester,
      const SingleChildScrollView(child: pulldown),
    );
  });

  testWidgets('a helping muscle is named by its part', (tester) async {
    await pumpZ(
      tester,
      const MuscleCard(
        main: Muscle.glutes,
        helpers: [Muscle.back],
        parts: {Muscle.back: MusclePart.lowerBack},
        shape: FigureShape.female,
      ),
    );

    expect(find.text('Glutes'), findsOneWidget);
    expect(find.text('with lower back'), findsOneWidget);
  });

  testWidgets('the upper chest lights the rest of the chest', (tester) async {
    await pumpZ(
      tester,
      const MuscleCard(
        main: Muscle.chest,
        helpers: [Muscle.shoulders],
        parts: {
          Muscle.chest: MusclePart.upperChest,
          Muscle.shoulders: MusclePart.frontShoulders,
        },
        shape: FigureShape.male,
      ),
    );

    expect(find.text('Upper chest'), findsOneWidget);
    expect(find.text('Chest, with front shoulders'), findsOneWidget);
    final figure = tester.widget<BodyFigure>(find.byType(BodyFigure).first);
    expect(figure.partTones, {
      MusclePart.chest: MuscleTone.helper,
      MusclePart.frontShoulders: MuscleTone.helper,
      MusclePart.upperChest: MuscleTone.main,
    });
  });
}
