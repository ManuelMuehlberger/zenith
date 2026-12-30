import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/cover.dart';
import 'package:zenith/theme/palettes.dart';
import 'package:zenith/ui/gallery/navigation_gallery.dart';
import 'package:zenith/ui/navigation.dart';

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

  testWidgets('its parts work', (tester) async {
    await pumpZ(
      tester,
      const SingleChildScrollView(child: NavigationGallery()),
    );

    await tester.tap(find.text('7d'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('6 months'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Workouts'));
    await tester.tap(find.text('Workouts'));
    await tester.pumpAndSettle();
    for (final bar in find.byType(ZRunningBar).evaluate().toList()) {
      (bar.widget as ZRunningBar).onTap();
      expect(
        (bar.widget as ZRunningBar).tint,
        RunningTones.light.coverTints[CoverColor.orange.index],
      );
    }

    expect(find.text('6m'), findsOneWidget);
    expect(find.text('Go'), findsOneWidget);
  });
}
