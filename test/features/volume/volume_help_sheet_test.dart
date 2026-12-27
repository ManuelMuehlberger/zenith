import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/features/volume/volume_help_sheet.dart';

import '../../helpers/redesign_checks.dart';

void main() {
  testWidgets('it speaks of the usual and of weight only where shown', (
    tester,
  ) async {
    Future<void> open({required bool usual, String? weightUnit}) async {
      await pumpZ(
        tester,
        Builder(
          builder: (context) => TextButton(
            onPressed: () =>
                showVolumeHelp(context, usual: usual, weightUnit: weightUnit),
            child: const Text('open'),
          ),
        ),
        size: const Size(360, 780),
        textScale: 2,
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(find.text('Warm-ups and cardio do not count.'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }

    await open(usual: false, weightUnit: 'lb');
    expect(find.textContaining('Your usual'), findsNothing);
    expect(find.textContaining('In lb, the chart'), findsOneWidget);
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(find.text(volumeHelpTitle), findsNothing);
  });
}
