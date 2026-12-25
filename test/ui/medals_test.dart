import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/ui/medals.dart';

import '../helpers/medals.dart';
import '../helpers/redesign_checks.dart';

void main() {
  forgetMedalsAfterEach();

  testWidgets('one library gives every medal', (tester) async {
    await pumpZ(
      tester,
      Column(
        children: [
          Medal(MedalLook.weeks(3), size: 104, label: '3 weeks'),
          const OpenMedal(
            value: '7',
            unit: 'weeks',
            progress: 0,
            stripes: 7,
            size: 104,
            label: '0 of 7',
          ),
        ],
      ),
    );

    expect(find.bySemanticsLabel('3 weeks'), findsOneWidget);
    expect(find.bySemanticsLabel('0 of 7'), findsOneWidget);
  });
}
