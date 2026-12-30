import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/features/running/progress_line.dart';
import 'package:zenith/theme/palettes.dart';

import 'running_harness.dart';

void main() {
  testWidgets('the current exercise is orange on the darker peach', (
    tester,
  ) async {
    await Running.pump(tester);

    final colours = tester
        .widgetList<ColoredBox>(
          find.descendant(
            of: find.byType(ProgressLine),
            matching: find.byType(ColoredBox),
          ),
        )
        .map((box) => box.color);
    expect(colours, contains(RunningTones.light.openSets));
    expect(colours, contains(RunningTones.light.laterSets));
  });

  testWidgets('one piece per exercise, as wide as its sets', (tester) async {
    final page = await Running.pump(tester);

    expect(find.bySemanticsLabel('5 of 13 sets done'), findsOneWidget);
    final pieces = tester.widgetList<Expanded>(
      find.descendant(
        of: find.byType(ProgressLine),
        matching: find.byType(Expanded),
      ),
    );
    expect(
      [for (final piece in pieces) piece.flex],
      [for (final exercise in page.workout.exercises) exercise.sets.length],
    );
  });
}
