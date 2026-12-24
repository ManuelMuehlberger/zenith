import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/ui/figure.dart';
import 'package:zenith/ui/gallery/figure_gallery.dart';

import '../../helpers/redesign_checks.dart';

const _gallery = SingleChildScrollView(child: FigureGallery());

void main() {
  testWidgets('turns and selects', (tester) async {
    await pumpZ(tester, _gallery);

    await tester.tap(find.bySemanticsLabel('Show the back'));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Show the front'), findsOneWidget);

    final figure = tester.widget<BodyFigure>(find.byType(BodyFigure).first);
    expect(figure.selected, isNull);
    figure.onTap!(figure.tones.keys.first);
    await tester.pump();
    expect(
      tester.widget<BodyFigure>(find.byType(BodyFigure).first).selected,
      figure.tones.keys.first,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('has targets of 44 with labels', (tester) async {
    await pumpZ(tester, _gallery);

    await expectAccessibleTargets(tester);
  });

  testWidgets('fits large text', (tester) async {
    await expectFitsLargeText(tester, _gallery);
  });
}
