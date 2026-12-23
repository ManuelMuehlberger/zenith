import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/muscle.dart';
import 'package:zenith/ui/figure.dart';

import '../helpers/redesign_checks.dart';

void main() {
  test('tones follow the share of the largest amount', () {
    expect(
      tonesFor({
        Muscle.chest: 10,
        Muscle.back: 8,
        Muscle.core: 7.9,
        Muscle.quads: 3.5,
        Muscle.calves: 3.4,
        Muscle.glutes: 0,
      }),
      {
        Muscle.chest: MuscleTone.strong,
        Muscle.back: MuscleTone.strong,
        Muscle.core: MuscleTone.medium,
        Muscle.quads: MuscleTone.medium,
        Muscle.calves: MuscleTone.light,
        Muscle.glutes: MuscleTone.none,
      },
    );
    expect(tonesFor({Muscle.chest: 0}), {Muscle.chest: MuscleTone.none});
  });

  testWidgets('a muscle can be tapped', (tester) async {
    Muscle? tapped;
    await pumpZ(
      tester,
      BodyFigure(
        shape: FigureShape.male,
        side: FigureSide.back,
        tones: const {},
        onTap: (muscle) => tapped = muscle,
        semanticLabel: 'Back of the body',
      ),
    );

    await tester.tap(find.text('Triceps'));

    expect(tapped, Muscle.triceps);
    expect(find.bySemanticsLabel('Back of the body'), findsOneWidget);
  });
}
