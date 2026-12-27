import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/features/strength/rings_help.dart';

import '../../helpers/redesign_checks.dart';

Future<void> _open(
  WidgetTester tester, {
  required bool hasJump,
  double textScale = 1,
  Size size = referenceSize,
}) async {
  await pumpZ(
    tester,
    Builder(
      builder: (context) => TextButton(
        onPressed: () => showRingsHelp(context, hasJump: hasJump),
        child: const Text('open'),
      ),
    ),
    size: size,
    textScale: textScale,
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('names the great jump only while there is one', (tester) async {
    await _open(tester, hasJump: false);
    expect(find.text('Your last 7 days'), findsOneWidget);
    expect(find.text('New best'), findsOneWidget);
    expect(find.text('Great jump'), findsNothing);

    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(find.text('Your last 7 days'), findsNothing);

    await _open(tester, hasJump: true);
    expect(find.text('Great jump'), findsOneWidget);
  });

  testWidgets('fits 320 wide at 200% text', (tester) async {
    await _open(
      tester,
      hasJump: true,
      textScale: 2,
      size: const Size(320, 568),
    );

    expect(tester.takeException(), isNull);
    expect(find.text('Done'), findsOneWidget);
  });
}
