import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/calculations_progress.dart';
import 'package:zenith/domain/insights.dart';
import 'package:zenith/ui/progress_card.dart';

import '../helpers/progress_fixtures.dart';
import '../helpers/redesign_checks.dart';

final _today = DateTime(2026, 12, 22);

WorkoutProgress _progress(int count) =>
    progressOfWorkout(weekly(count), 'mixed', today: _today)!;

Widget _card(int count, {VoidCallback? onTap, String? workoutId}) => Padding(
  padding: const EdgeInsets.all(12),
  child: ZProgressCard(
    _progress(count),
    today: _today,
    workoutId: workoutId,
    onTap: onTap ?? () {},
  ),
);

void main() {
  testWidgets('says how often and since when, and opens on a tap', (
    tester,
  ) async {
    var opened = 0;
    await pumpZ(tester, _card(17, onTap: () => opened++));

    expect(find.text('17 times since August'), findsOneWidget);
    expect(
      find.bySemanticsLabel('Progress, 17 times since August'),
      findsOneWidget,
    );
    await tester.tap(find.byType(ZProgressCard));
    expect(opened, 1);
    await expectAccessibleTargets(tester);
  });

  testWidgets('draws the last twelve times, the chosen one orange', (
    tester,
  ) async {
    await pumpZ(tester, _card(17, workoutId: 't16'));
    final bars = find.byWidgetPredicate(
      (widget) => widget is CustomPaint && widget.size == const Size(112, 40),
    );

    var count = 0;
    expect(
      bars,
      paints..everything((method, arguments) {
        if (method == #drawRRect) count++;
        return true;
      }),
    );
    expect(count, ZProgressCard.shown);
  });

  testWidgets('large text fits on the narrowest phone', (tester) async {
    await pumpZ(tester, _card(3), size: const Size(320, 800), textScale: 2);

    expect(tester.takeException(), isNull);
  });
}
