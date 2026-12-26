import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/muscle.dart';
import 'package:zenith/features/first_start/figure_step.dart';
import 'package:zenith/theme/palettes.dart';
import 'package:zenith/theme/zenith_tokens.dart';
import 'package:zenith/ui/figure.dart';

import '../../helpers/dark.dart';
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

  testWidgets('the grey figure has the body of the dark one', (tester) async {
    await pumpZ(
      tester,
      inDark(
        scrolling(FigureStep(selected: FigureShape.male, onSelected: (_) {})),
      ),
    );

    // The chosen figure is a BodyFigure, the only other painting is the grey.
    final grey = find.descendant(
      of: find.bySemanticsLabel('Female figure'),
      matching: find.byType(CustomPaint),
    );
    expect(
      grey.last,
      paints
        ..path(color: FigureTones.inDark.ponytail)
        ..path(color: FigureTones.inDark.body)
        ..path(color: FigureTones.inDark.detail),
    );
    final borders = tester
        .widgetList<Container>(find.byType(Container))
        .map((box) => box.foregroundDecoration)
        .whereType<BoxDecoration>()
        .map((d) => d.border);
    expect(borders.single, Border.all(color: ZColors.dark.selected, width: 3));
  });
}
