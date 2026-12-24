import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/dev/gallery.dart';

import '../helpers/redesign_checks.dart';

void main() {
  testWidgets('opens every gallery at both text sizes', (tester) async {
    await pumpZ(tester, const GalleryPage());

    for (final name in galleries.keys) {
      await tester.scrollUntilVisible(find.text(name), 100);
      await tester.tap(find.text(name));
      await tester.pumpAndSettle();
      await tester.tap(find.text('200% text'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: name);
      Navigator.of(tester.element(find.text(name).first)).pop();
      await tester.pumpAndSettle();
    }
  });
}
