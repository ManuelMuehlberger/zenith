import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/ui/mood_faces.dart';

import '../../helpers/redesign_checks.dart';
import 'finish_harness.dart';

void main() {
  testWidgets('tapping the chosen face again removes it', (tester) async {
    final page = await Finishing.pump(tester);

    expect(find.byType(MoodFaces), findsOneWidget);
    await page.tap('Okay');
    expect(find.text('Okay'), findsOneWidget);
    await page.tap('Okay');

    expect(find.text('Okay'), findsNothing);
    expect(page.haptics, hasLength(1), reason: 'only the opening');
  });

  testWidgets('one tap opens the note with the keyboard', (tester) async {
    final page = await Finishing.pump(tester);

    await page.tap('Add a note');

    expect(find.byType(TextField), findsOneWidget);
    expect(tester.testTextInput.isVisible, isTrue);
    await expectAccessibleTargets(tester);
  });

  testWidgets('five faces fit a screen 320 wide', (tester) async {
    await Finishing.pump(tester, size: const Size(320, 1400));

    expect(tester.takeException(), isNull);
    await expectAccessibleTargets(tester);
  });
}
