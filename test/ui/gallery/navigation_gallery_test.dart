import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/ui/gallery/navigation_gallery.dart';

import '../../helpers/redesign_checks.dart';

void main() {
  testWidgets('shows every state without overflow', (tester) async {
    await pumpZ(
      tester,
      const SingleChildScrollView(child: NavigationGallery()),
    );
    await tester.pump();

    expect(tester.takeException(), isNull);
  });

  testWidgets('fits large text', (tester) async {
    await expectFitsLargeText(
      tester,
      const SingleChildScrollView(child: NavigationGallery()),
    );
  });
}
