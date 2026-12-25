import '../../helpers/medals.dart';
import 'new_best_harness.dart';
import 'package:zenith/features/running/close_layer.dart';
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

final _backdrop = find.byWidgetPredicate(
  (w) => w is CustomPaint && w.painter is BackdropPainter,
);

BackdropPainter _painter(WidgetTester tester) =>
    tester.widget<CustomPaint>(_backdrop).painter! as BackdropPainter;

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
    // Its name is read once, as the way to its page.
    expect(
      find.bySemanticsLabel(RegExp('^Overhead press, open exercise')),
      findsOneWidget,
    );
  });

  testWidgets('the darkening is cut with the corners of the card', (
    tester,
  ) async {
    final page = await Running.pump(tester);

    await page.tap('Weight');

    final drawn = tester.widget<ClipRRect>(
      find
          .descendant(
            of: find.byType(CardShell),
            matching: find.byType(ClipRRect),
          )
          .first,
    );
    expect(_painter(tester).dim.corners, drawn.borderRadius);
  });

  testWidgets('with a new best the filling covers only the time', (
    tester,
  ) async {
    await logBench(tester);

    final card = tester.getRect(find.bySemanticsLabel('Current exercise'));
    final fill = tester.getRect(find.byType(RestFill));
    expect(fill.height, lessThan(card.height / 2));
    expect(fill.bottom, closeTo(card.bottom, 1));
  });
}
