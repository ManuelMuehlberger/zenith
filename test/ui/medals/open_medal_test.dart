import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/theme/palettes.dart';
import 'package:zenith/ui/medals/open_medal.dart';

import '../../helpers/redesign_checks.dart';

OpenMedal _medal({double size = 104, String? label = '3 of 7 weeks'}) =>
    OpenMedal(
      value: '7',
      unit: 'weeks',
      progress: 3 / 7,
      stripes: 7,
      size: size,
      label: label,
    );

void main() {
  testWidgets('has a stripe for each step, the reached ones dark', (
    tester,
  ) async {
    await pumpZ(tester, _medal());

    final ring = find.descendant(
      of: find.byType(OpenMedal),
      matching: find.byType(CustomPaint),
    );
    var pattern = paints;
    for (var i = 0; i < 7; i++) {
      pattern = pattern
        ..arc(
          color: i < 3 ? MedalTones.light.progress : MedalTones.light.track,
        );
    }
    expect(ring.first, pattern);
    expect(find.text('weeks'), findsOneWidget);
    expect(find.bySemanticsLabel('3 of 7 weeks'), findsOneWidget);
  });

  testWidgets('leaves the unit out when small', (tester) async {
    await pumpZ(tester, _medal(size: 72, label: null), textScale: 2);

    expect(find.text('7'), findsOneWidget);
    expect(find.text('weeks'), findsNothing);
    expect(tester.getSize(find.byType(OpenMedal)), const Size(72, 72));
  });

  testWidgets('its ring follows a change of appearance', (tester) async {
    await pumpZ(tester, _medal());
    await pumpZ(tester, _medal(), dark: true);
    await tester.pumpAndSettle();

    final ring = find.descendant(
      of: find.byType(OpenMedal),
      matching: find.byType(CustomPaint),
    );
    var pattern = paints;
    for (var i = 0; i < 7; i++) {
      pattern = pattern
        ..arc(color: i < 3 ? MedalTones.dark.progress : MedalTones.dark.track);
    }
    expect(ring.first, pattern);
  });
}
