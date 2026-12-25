import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/ui/charts.dart';
import 'package:zenith/ui/gallery/charts_gallery.dart';
import 'package:zenith/ui/medals.dart';

import '../../helpers/redesign_checks.dart';

const _gallery = SingleChildScrollView(child: ChartsGallery());

void main() {
  testWidgets('shows every state without overflow', (tester) async {
    await pumpZ(tester, _gallery);
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
  });

  testWidgets('leaves the medals to their own page', (tester) async {
    await pumpZ(tester, _gallery);

    expect(find.byType(Medal), findsNothing);
    expect(find.byType(TurningMedal), findsNothing);
  });

  testWidgets('fits large text', (tester) async {
    await expectFitsLargeText(tester, _gallery);
  });

  testWidgets('targets are large enough and labelled', (tester) async {
    await pumpZ(tester, _gallery, size: const Size(390, 3000));

    await expectAccessibleTargets(tester);
  });

  testWidgets('is still when the phone asks for less motion', (tester) async {
    await expectStillWhenCalm(tester, _gallery);
  });

  testWidgets('a bar and a point can be picked', (tester) async {
    await pumpZ(tester, _gallery);

    await tester.tapAt(
      tester.getTopLeft(find.byType(ZBars).first) + const Offset(10, 60),
    );
    await tester.pump();
    await tester.tapAt(tester.getTopLeft(find.byType(ZLine).first));
    await tester.pump();

    expect(tester.widget<ZBars>(find.byType(ZBars).first).selected, 0);
    expect(tester.widget<ZLine>(find.byType(ZLine).first).selected, 0);
  });
}
