import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/ui/gallery/medals_gallery.dart';
import 'package:zenith/ui/medals.dart';

import '../../helpers/medals.dart';
import '../../helpers/redesign_checks.dart';

void main() {
  forgetMedalsAfterEach();

  testWidgets('shows one turning medal of each shape', (tester) async {
    await pumpZ(
      tester,
      const SingleChildScrollView(child: MedalsGallery()),
      calm: true,
    );

    final turning = tester.widgetList<TurningMedal>(find.byType(TurningMedal));
    expect(turning.map((m) => m.look.shape).toSet(), MedalShape.values.toSet());
    expect(find.byType(OpenMedal), findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });
}
