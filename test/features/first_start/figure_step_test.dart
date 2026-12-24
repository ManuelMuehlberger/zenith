import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/muscle.dart';
import 'package:zenith/features/first_start/figure_step.dart';
import 'package:zenith/ui/figure.dart';

import '../../helpers/redesign_checks.dart';
import 'first_start_harness.dart';

void main() {
  testWidgets('colours the chosen figure only', (tester) async {
    FigureShape? chosen;
    await pumpZ(
      tester,
      StatefulBuilder(
        builder: (context, setState) => scrolling(
          FigureStep(
            selected: chosen,
            onSelected: (shape) => setState(() => chosen = shape),
          ),
        ),
      ),
    );
    expect(find.byType(BodyFigure), findsNothing);

    await tap(tester, 'Female figure');

    expect(chosen, FigureShape.female);
    expect(
      tester.widget<BodyFigure>(find.byType(BodyFigure)).shape,
      FigureShape.female,
    );
    await expectAccessibleTargets(tester);
  });

  testWidgets('fits large text', (tester) async {
    await expectFitsLargeText(
      tester,
      scrolling(FigureStep(selected: FigureShape.male, onSelected: (_) {})),
    );
  });
}
