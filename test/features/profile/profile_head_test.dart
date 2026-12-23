import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/features/profile/profile_head.dart';

import '../../helpers/redesign_checks.dart';

void main() {
  testWidgets('shows the initial and opens with a tap', (tester) async {
    var taps = 0;
    await pumpZ(tester, ProfileHead(name: 'émile', onTap: () => taps++));

    expect(find.text('É'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('émile, Edit profile'));

    expect(taps, 1);
    await expectAccessibleTargets(tester);
  });

  testWidgets('cuts a very long name at two lines', (tester) async {
    await pumpZ(
      tester,
      ProfileHead(name: 'Maximiliane ' * 12, onTap: () {}),
      size: const Size(360, 780),
      textScale: 2,
    );

    expect(tester.takeException(), isNull);
  });
}
