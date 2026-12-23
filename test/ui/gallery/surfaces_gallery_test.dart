import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/ui/gallery/surfaces_gallery.dart';

import '../../helpers/redesign_checks.dart';

const _gallery = Material(
  child: SingleChildScrollView(child: SurfacesGallery()),
);

void main() {
  testWidgets('shows every state without overflow', (tester) async {
    await pumpZ(tester, _gallery);
    await tester.pump();

    expect(tester.takeException(), isNull);
  });

  testWidgets('its sheet and notes open', (tester) async {
    await pumpZ(tester, _gallery, size: const Size(390, 2000));

    await tester.tap(find.text('Show a note'));
    await tester.pumpAndSettle();
    expect(find.text('Push day deleted'), findsOneWidget);
    await tester.tap(find.text('Show a short note'));
    await tester.pumpAndSettle();
    expect(find.text('Backup file saved'), findsOneWidget);
    await tester.pump(const Duration(seconds: 4));

    await tester.tap(find.text('Open a sheet'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(find.text('Edit profile'), findsNothing);
  });

  testWidgets('fits large text', (tester) async {
    await expectFitsLargeText(tester, _gallery);
  });
}
