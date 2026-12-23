import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/theme/zenith_tokens.dart';
import 'package:zenith/ui/navigation.dart';

import '../../helpers/redesign_checks.dart';

/// The press and focus look, seen on the running bar.
void main() {
  Widget bar({bool restOver = false}) => ZRunningBar(
    workoutName: 'Push day',
    title: 'Overhead press',
    subtitle: 'Set 2 of 3',
    cover: const SizedBox.square(dimension: 48),
    restOver: restOver,
    onTap: () {},
  );

  for (final (restOver, ring) in [
    (false, ZColors.light.accent),
    (true, ZColors.light.ink),
  ]) {
    testWidgets('keyboard focus draws a ring, rest over: $restOver', (
      tester,
    ) async {
      FocusManager.instance.highlightStrategy =
          FocusHighlightStrategy.alwaysTraditional;
      addTearDown(
        () => FocusManager.instance.highlightStrategy =
            FocusHighlightStrategy.automatic,
      );
      await pumpZ(tester, bar(restOver: restOver));

      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();

      expect(
        find.descendant(
          of: find.byType(ZRunningBar),
          matching: find.byType(CustomPaint),
        ),
        paints
          ..rrect()
          ..rrect(color: ring, strokeWidth: 3),
      );
    });
  }

  testWidgets('shrinks to 0.95 while pressed', (tester) async {
    await pumpZ(tester, bar());

    final press = await tester.press(find.byType(ZRunningBar));
    await tester.pumpAndSettle();
    expect(
      tester.widget<AnimatedScale>(find.byType(AnimatedScale)).scale,
      0.95,
    );

    await press.up();
    await tester.pumpAndSettle();
    expect(tester.widget<AnimatedScale>(find.byType(AnimatedScale)).scale, 1);
  });
}
