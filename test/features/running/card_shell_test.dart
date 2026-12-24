import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/features/running/card_shell.dart';
import 'package:zenith/theme/palettes.dart';

import 'running_harness.dart';

double _filled(WidgetTester tester) => tester
    .widget<FractionallySizedBox>(
      find.descendant(
        of: find.byType(RestFill),
        matching: find.byType(FractionallySizedBox),
      ),
    )
    .widthFactor!;

void main() {
  testWidgets('the filling shrinks with the rest', (tester) async {
    final page = await Running.pump(tester, resting: true);
    expect(_filled(tester), closeTo(72 / 120, 0.01));
    final fill = tester.widget<ColoredBox>(
      find.descendant(
        of: find.byType(RestFill),
        matching: find.byType(ColoredBox),
      ),
    );
    expect(fill.color, RunningPalette.restFill);

    await page.pass(const Duration(seconds: 36));

    expect(_filled(tester), closeTo(36 / 120, 0.01));
  });

  testWidgets('only the exercise in the card is read and touched', (
    tester,
  ) async {
    await Running.pump(tester);

    expect(find.bySemanticsLabel('Current exercise'), findsOneWidget);
    expect(find.bySemanticsLabel('Exercise options'), findsOneWidget);
    // Its row is below the card.
    expect(find.bySemanticsLabel('Overhead press'), findsOneWidget);
  });
}
