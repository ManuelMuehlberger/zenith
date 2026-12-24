import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/ui/gallery/cover_gallery.dart';

import '../../helpers/redesign_checks.dart';

void main() {
  testWidgets('shows every state without overflow', (tester) async {
    await pumpZ(tester, const SingleChildScrollView(child: CoverGallery()));
    await tester.pump();

    expect(tester.takeException(), isNull);
  });

  testWidgets('fits large text', (tester) async {
    await expectFitsLargeText(
      tester,
      const SingleChildScrollView(child: CoverGallery()),
    );
  });

  testWidgets('plays the finish animation again', (tester) async {
    await pumpZ(tester, const SingleChildScrollView(child: CoverGallery()));
    await tester.pumpAndSettle();
    final again = find.text('Play mosaic again');
    await tester.ensureVisible(again);

    await tester.tap(again);
    await tester.pump();

    expect(tester.hasRunningAnimations, isTrue);
    await tester.pumpAndSettle();
  });
}
