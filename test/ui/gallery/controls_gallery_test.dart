import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/ui/controls.dart';
import 'package:zenith/ui/gallery/controls_gallery.dart';

import '../../helpers/dark.dart';
import '../../helpers/redesign_checks.dart';

void main() {
  testWidgets('shows the kinds of a set, light and dark', (tester) async {
    await pumpZ(tester, const SingleChildScrollView(child: ControlsGallery()));

    expect(find.byType(ZSetKinds), findsNWidgets(2));
  });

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
    final fields = tester.widgetList<ZTextField>(find.byType(ZTextField));
    expect({for (final field in fields) field.kind}, {...ZFieldKind.values});
    expect(fields.map((field) => field.input), contains(ZFieldInput.secret));
    expect(find.byType(ZMoreButton), findsOneWidget);
    expect(find.byType(ZInfoButton), findsWidgets);
    await expectAccessibleTargets(tester);
  });

  testWidgets('every button on orange reads in both appearances', (
    tester,
  ) async {
    for (final dark in [false, true]) {
      await pumpZ(
        tester,
        SingleChildScrollView(
          child: inDark(const ControlsGallery(), dark: dark),
        ),
      );
      await tester.pumpAndSettle();

      final buttons = find.byWidgetPredicate(
        (widget) => widget is ZButton && widget.onOrange,
      );
      expect(buttons, findsWidgets);
      expectTextsRead(tester, buttons.first);
    }
  });
}
