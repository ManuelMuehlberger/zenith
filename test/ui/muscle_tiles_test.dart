import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/muscle.dart';
import 'package:zenith/ui/figure/geometry.dart';
import 'package:zenith/ui/muscle_tiles.dart';

import '../helpers/redesign_checks.dart';

const _split = [Muscle.chest, Muscle.back, Muscle.shoulders, Muscle.core];

Widget _tiles(
  Muscle muscle, {
  MusclePart? chosen,
  FigureShape shape = FigureShape.female,
  ValueChanged<MusclePart>? onTap,
}) => ZMuscleTiles(
  muscle: muscle,
  shape: shape,
  chosen: chosen,
  onTap: onTap ?? (_) {},
);

void main() {
  test('every part is seen on its side of both bodies', () {
    for (final shape in FigureShape.values) {
      for (final part in MusclePart.values) {
        final geometry = FigureGeometry.of(shape, sideOfPart(part));
        expect(geometry.parts[part], isNotNull, reason: '$shape $part');
      }
    }
    expect(sideOfPart(MusclePart.rearShoulders), FigureSide.back);
    expect(sideOfPart(MusclePart.sideShoulders), FigureSide.front);
  });

  testWidgets('a card for each part, the chosen one says so', (tester) async {
    final taps = <MusclePart>[];
    final semantics = tester.ensureSemantics();
    await pumpZ(
      tester,
      _tiles(Muscle.back, chosen: MusclePart.lats, onTap: taps.add),
    );

    expect(
      tester.getSemantics(find.bySemanticsLabel('Lats')),
      isSemantics(label: 'Lats', value: 'chosen', isButton: true),
    );
    await tester.tap(find.text('Traps'));
    expect(taps, [MusclePart.traps]);
    semantics.dispose();
  });

  testWidgets('fits narrow phones and large text, light and dark', (
    tester,
  ) async {
    for (final muscle in _split) {
      for (final scale in [1.0, 2.0]) {
        for (final dark in [false, true]) {
          await pumpZ(
            tester,
            _tiles(muscle, shape: FigureShape.male),
            size: const Size(320, 640),
            textScale: scale,
            dark: dark,
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          await expectAccessibleTargets(tester);
        }
      }
    }
  });

  testWidgets('cards keep their words whole and the row scrolls', (
    tester,
  ) async {
    await pumpZ(
      tester,
      _tiles(Muscle.shoulders),
      size: const Size(320, 640),
      textScale: 2,
    );

    final side = tester.getSize(find.text('Side shoulders'));
    // Two lines, not broken inside a word.
    expect(side.height, lessThan(80));
    final scroll = tester.state<ScrollableState>(find.byType(Scrollable));
    expect(scroll.position.maxScrollExtent, greaterThan(0));
  });
}
