import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/ui/gallery/icons_gallery.dart';
import 'package:zenith/ui/icons.dart';

import '../../helpers/redesign_checks.dart';

void main() {
  testWidgets('shows every state without overflow', (tester) async {
    await pumpZ(tester, const SingleChildScrollView(child: IconsGallery()));
    await tester.pump();

    expect(tester.takeException(), isNull);
  });

  testWidgets('fits large text', (tester) async {
    await expectFitsLargeText(
      tester,
      const SingleChildScrollView(child: IconsGallery()),
    );
  });

  testWidgets('shows every icon, kind and face', (tester) async {
    await pumpZ(tester, const SingleChildScrollView(child: IconsGallery()));

    expect(
      find.byType(ZGlyph, skipOffstage: false),
      findsNWidgets(ZIcon.values.length * 4),
    );
    expect(find.byType(EquipmentIcon), findsNWidgets(5));
    expect(find.byType(MoodFace), findsNWidgets(5));
  });
}
