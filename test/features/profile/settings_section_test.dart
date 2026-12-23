import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/features/profile/settings_section.dart';

import '../../helpers/redesign_checks.dart';

void main() {
  testWidgets('a switch row is one switch that the row toggles', (
    tester,
  ) async {
    final values = <bool>[];
    await pumpZ(
      tester,
      SettingsSection(
        'Training',
        rows: [SwitchRow(title: 'Vibrate', value: true, onChanged: values.add)],
      ),
    );
    final semantics = tester.ensureSemantics();

    expect(find.text('Training'), findsOneWidget);
    expect(find.bySemanticsLabel('Vibrate'), findsOneWidget);
    await tester.tap(find.text('Vibrate'));
    await tester.tapAt(tester.getCenter(find.byType(SwitchRow)));

    expect(values, [false, false]);
    semantics.dispose();
    await expectAccessibleTargets(tester);
  });
}
