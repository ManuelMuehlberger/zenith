import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/ui/controls.dart';
import 'package:zenith/ui/gallery/controls_gallery.dart';

import '../../helpers/redesign_checks.dart';

void main() {
  testWidgets('shows every state without overflow', (tester) async {
    await pumpZ(tester, const SingleChildScrollView(child: ControlsGallery()));
    await tester.pump();

    expect(tester.takeException(), isNull);
  });

  testWidgets('fits large text', (tester) async {
    await expectFitsLargeText(
      tester,
      const SingleChildScrollView(child: ControlsGallery()),
    );
  });

  testWidgets('has every kind, with targets large enough', (tester) async {
    await pumpZ(tester, const SingleChildScrollView(child: ControlsGallery()));
    await tester.pumpAndSettle();

    for (final kind in ZButtonKind.values) {
      expect(find.widgetWithText(ZButton, kind.name), findsOneWidget);
    }
    expect(
      tester.widgetList<ZTextField>(find.byType(ZTextField)).map((f) => f.kind),
      unorderedEquals(ZFieldKind.values),
    );
    await expectAccessibleTargets(tester);
  });
}
