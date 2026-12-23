import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/cover.dart';
import 'package:zenith/ui/cover.dart';

import '../helpers/redesign_checks.dart';

const _spec = CoverSpec(style: CoverStyle.rings, color: CoverColor.peach);

void main() {
  testWidgets('a cover has the size it is given', (tester) async {
    await pumpZ(tester, const WorkoutCover(_spec, size: 116));

    expect(tester.getSize(find.byType(WorkoutCover)), const Size(116, 116));
  });

  testWidgets('the animation ends in its target and reports once', (
    tester,
  ) async {
    var done = 0;
    await pumpZ(
      tester,
      SizedBox(
        width: 390,
        height: 600,
        child: CoverBuildAnimation(
          spec: _spec,
          target: const Rect.fromLTWH(20, 30, 116, 116),
          onDone: () => done++,
        ),
      ),
    );
    await tester.tap(find.byType(CoverBuildAnimation));

    expect(done, 1);
    expect(tester.getSize(find.byType(WorkoutCover)), const Size(116, 116));
  });
}
