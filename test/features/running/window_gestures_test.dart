import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/features/running/window_gestures.dart';
import 'package:zenith/features/running/window_motion.dart';

import '../../helpers/redesign_checks.dart';

Future<WindowMotion> _pump(WidgetTester tester, {bool enabled = true}) async {
  final motion = WindowMotion(tester, position: 1, onSettled: () {});
  addTearDown(motion.dispose);
  await pumpZ(
    tester,
    WindowGestures(
      motion: motion,
      first: 1,
      last: 3,
      contentAt: (_) => null,
      enabled: enabled,
      child: const SizedBox.expand(),
    ),
  );
  return motion;
}

Future<void> _drag(WidgetTester tester, double way) async {
  await tester.timedDrag(
    find.byType(WindowGestures),
    Offset(0, way),
    const Duration(milliseconds: 600),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('a drag up rolls to the next exercise', (tester) async {
    final motion = await _pump(tester);

    await _drag(tester, -150);

    expect(motion.aim, 2);
  });

  testWidgets('does nothing while a row is moved', (tester) async {
    final motion = await _pump(tester, enabled: false);

    await _drag(tester, -150);

    expect(motion.aim, 1);
  });
}
