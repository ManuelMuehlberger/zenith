import 'package:zenith/domain/muscle.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/exercise.dart';
import 'package:zenith/features/exercises/exercise_row.dart';
import 'package:zenith/theme/zenith_tokens.dart';
import 'package:zenith/ui/controls.dart';
import 'package:zenith/ui/icons.dart';

import '../../helpers/contrast.dart';
import '../../helpers/dark.dart';
import '../../helpers/redesign_checks.dart';
import 'exercises_harness.dart';

void main() {
  const bare = ExerciseInfo(
    id: 'carry',
    name: 'A carry with a very long name that has to wrap onto a second line',
    kind: ExerciseKind.strength,
    equipment: Equipment.barbell,
  );

  test('names the muscle and the equipment', () {
    expect(exerciseLine(bare), 'Barbell');
    final squat = sampleStores().exercises.byId('front-squat')!;
    expect(exerciseLine(squat), 'Quads, barbell');
    final bike = sampleStores().exercises.byId('exercise-bike')!;
    expect(exerciseLine(bike), 'Cardio, machine');
  });

  testWidgets('has one target for the row, the info and the mark', (
    tester,
  ) async {
    final taps = <String>[];
    final row = ExerciseRow(
      exercise: bare,
      added: true,
      onTap: () => taps.add('row'),
      onInfo: () => taps.add('info'),
    );
    await pumpZ(tester, row);

    expect(find.byType(EquipmentIcon), findsOneWidget);
    expect(find.byType(ZInfoButton), findsOneWidget);
    await tap(tester, 'About ${bare.name}');
    await tap(tester, 'Take out ${bare.name}');
    await tap(tester, '${bare.name}, Barbell');

    expect(taps, ['info', 'row', 'row']);
    await expectAccessibleTargets(tester);
    await expectFitsLargeText(tester, row);
  });

  for (final (scale, lines) in const [
    (1.0, 2),
    (1.3, 2),
    (1.95, 4),
    (2.0, 4),
  ]) {
    testWidgets('at $scale a long name takes up to $lines lines', (
      tester,
    ) async {
      const exercise = ExerciseInfo(
        id: 'incline',
        name: 'Incline dumbbell bench press',
        kind: ExerciseKind.strength,
        equipment: Equipment.dumbbell,
      );
      await pumpZ(
        tester,
        ExerciseRow(exercise: exercise, added: false, onTap: () {}),
        size: const Size(360, 780),
        textScale: scale,
      );

      final name = tester.renderObject<RenderParagraph>(
        find.text(exercise.name),
      );
      expect(name.maxLines, lines);
      expect(name.didExceedMaxLines, isFalse);
    });
  }

  testWidgets('says why it cannot be chosen', (tester) async {
    var taps = 0;
    await pumpZ(
      tester,
      ExerciseRow(
        exercise: bare,
        detail: 'In this workout',
        onTap: null,
        onInfo: () => taps++,
      ),
    );

    expect(find.text('In this workout'), findsOneWidget);
    final label = '${bare.name}, Barbell, In this workout';
    expect(
      tester.getSemantics(find.bySemanticsLabel(label)),
      matchesSemantics(label: label, isButton: true, hasEnabledState: true),
    );
    await tap(tester, 'About ${bare.name}');
    expect(taps, 1);
  });

  testWidgets('its plus stands on a circle lighter than a dark card', (
    tester,
  ) async {
    await pumpZ(
      tester,
      inDark(
        Builder(
          builder: (context) => ColoredBox(
            color: context.z.card,
            child: ExerciseRow(
              exercise: bare,
              added: false,
              onTap: () {},
              onInfo: () {},
            ),
          ),
        ),
      ),
    );

    final plus = find.byWidgetPredicate(
      (w) => w is ZGlyph && w.icon == ZIcon.add,
    );
    final ground = groundsOf(tester, plus).single;
    expect(contrastOf(ground, ZColors.dark.card), greaterThan(1.2));
    expectIconsRead(tester, find.byType(ExerciseRow));
    expectTextsRead(tester, find.byType(ExerciseRow));
  });

  test('a known part takes the place of the muscle', () {
    const pulldown = ExerciseInfo(
      id: 'lat-pulldown',
      name: 'Lat pulldown',
      kind: ExerciseKind.strength,
      equipment: Equipment.machine,
      main: Muscle.back,
      parts: {Muscle.back: MusclePart.lats},
    );
    expect(exerciseLine(pulldown), 'Lats, machine');
  });
}
