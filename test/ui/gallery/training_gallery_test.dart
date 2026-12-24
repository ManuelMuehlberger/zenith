import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/ui/gallery/training_gallery.dart';
import 'package:zenith/ui/training.dart';

import '../../helpers/redesign_checks.dart';

void main() {
  testWidgets('shows every state without overflow', (tester) async {
    await pumpZ(tester, const SingleChildScrollView(child: TrainingGallery()));
    await tester.pump();

    expect(tester.takeException(), isNull);
  });

  testWidgets('its components can be tried out', (tester) async {
    await pumpZ(tester, const SingleChildScrollView(child: TrainingGallery()));

    await tester.tap(find.bySemanticsLabel('Take the outer plates off').first);
    await tester.pumpAndSettle();
    final wheel = tester.getRect(find.byType(NumberWheel).first);
    await tester.tapAt(wheel.bottomCenter - const Offset(0, 20));
    await tester.pumpAndSettle();

    expect(
      tester.widget<NumberWheel>(find.byType(NumberWheel).first).value,
      42.5,
    );
    final barbell = tester.widget<ZWeightPicker>(
      find.byType(ZWeightPicker).first,
    );
    expect(barbell.kg, 60);
    expect(find.byType(PlateFace), findsWidgets);
    expect(
      tester.widget<NumberWheel>(find.byType(NumberWheel).first).grid,
      const StepGrid(2.5),
    );
  });

  testWidgets('fits large text', (tester) async {
    await expectFitsLargeText(
      tester,
      const SingleChildScrollView(child: TrainingGallery()),
    );
  });
}
