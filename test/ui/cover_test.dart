import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/cover.dart';
import 'package:zenith/theme/palettes.dart';
import 'package:zenith/theme/zenith_tokens.dart';
import 'package:zenith/ui/cover.dart';
import 'package:zenith/ui/cover/cover_painting.dart';

import '../helpers/redesign_checks.dart';

const _spec = CoverSpec(
  style: CoverStyle.rings,
  color: CoverColor.peach,
  exercises: [
    CoverExercise(family: CoverFamily.chest, sets: 4, firstReps: 8),
    CoverExercise(family: CoverFamily.arms, sets: 3, firstReps: 12),
  ],
);

Finder get _picture => find.descendant(
  of: find.byType(WorkoutCover),
  matching: find.byType(CustomPaint),
);

void main() {
  setUp(CoverImages.shared.clear);

  testWidgets('a cover has its size and is silent for screen readers', (
    tester,
  ) async {
    await pumpZ(tester, const WorkoutCover(_spec, size: ZSize.coverInRow));

    expect(tester.getSize(find.byType(WorkoutCover)), const Size(48, 48));
    expect(
      find.descendant(
        of: find.byType(WorkoutCover),
        matching: find.byType(ExcludeSemantics),
      ),
      findsOneWidget,
    );
  });

  testWidgets('a small cover has no edge unless asked for the ring', (
    tester,
  ) async {
    await pumpZ(tester, const WorkoutCover(_spec, size: 48));
    expect(_picture, isNot(paints..drrect()));

    await pumpZ(tester, const WorkoutCover(_spec, size: 48, ring: true));
    expect(_picture, paints..drrect(color: CoverPalette.hairline));
  });

  testWidgets('the corner is a quarter of the size unless given', (
    tester,
  ) async {
    CoverImages.shared.clear();
    await pumpZ(
      tester,
      const Row(
        children: [
          WorkoutCover(_spec, size: 48),
          WorkoutCover(_spec, size: 48, corner: 8),
        ],
      ),
    );

    // Two pictures, as they differ in their corners.
    expect(CoverImages.shared.length, 2);
  });

  testWidgets('a large cover always has its shadow and ring', (tester) async {
    await pumpZ(tester, const WorkoutCover(_spec, size: ZSize.coverOnPlan));

    expect(
      _picture,
      paints
        ..rrect()
        ..drrect(color: CoverPalette.largeHairline)
        ..something((method, _) => method == #drawImageRect),
    );
  });

  testWidgets('paints an image with the pixels of the screen once', (
    tester,
  ) async {
    await pumpZ(
      tester,
      const MediaQuery(
        data: MediaQueryData(devicePixelRatio: 3),
        child: Row(
          children: [
            WorkoutCover(_spec, size: 48),
            WorkoutCover(_spec, size: 48),
          ],
        ),
      ),
    );

    expect(CoverImages.shared.length, 1);
    expect(CoverImages.shared.bytes, 144 * 144 * 4);
  });
}
