import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/features/running/number_field.dart';
import 'package:zenith/features/running/running_workout_page.dart';
import 'package:zenith/features/running/window_gestures.dart';
import 'package:zenith/features/running/window_motion.dart';

import '../../helpers/redesign_checks.dart';
import 'running_harness.dart';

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

Rect _field(WidgetTester tester, String label) =>
    tester.getRect(find.bySemanticsLabel(label));

/// A quick flick, fast and long enough to roll.
Future<void> _flick(WidgetTester tester, Offset from, Offset way) async {
  await tester.timedDragFrom(from, way, const Duration(milliseconds: 80));
  await tester.pumpAndSettle();
  await tester.pump(const Duration(seconds: 1));
}

/// Where a finger comes down beside the fields of the open set.
final _beside = <String, Offset Function(Rect weight, Rect reps)>{
  'just above the fields': (w, r) => w.topCenter - const Offset(0, 10),
  'just below the fields': (w, r) => r.bottomCenter + const Offset(0, 10),
  'between the fields': (w, r) => Offset((w.right + r.left) / 2, w.center.dy),
  'left of the fields': (w, r) => w.centerLeft - const Offset(12, 0),
  'right of the fields': (w, r) => r.centerRight + const Offset(12, 0),
};

void main() {
  for (final MapEntry(key: name, value: at) in _beside.entries) {
    testWidgets('a flick $name rolls no exercise', (tester) async {
      final page = await Running.pump(tester);
      final open = page.openName;
      final from = at(_field(tester, 'Weight'), _field(tester, 'Reps'));

      // Up, and down, and at a slant.
      for (final way in const [
        Offset(0, -140),
        Offset(0, 140),
        Offset(90, -130),
        Offset(-90, 130),
      ]) {
        await _flick(tester, from, way);
        expect(page.openName, open, reason: '$way');
        expect(find.byType(RunningWorkoutPage), findsOneWidget);
      }
    });
  }

  testWidgets('a slow long drag beside the fields rolls none either', (
    tester,
  ) async {
    final page = await Running.pump(tester);
    final open = page.openName;
    final from = _field(tester, 'Weight').topCenter - const Offset(0, 10);

    await tester.timedDragFrom(
      from,
      const Offset(0, -300),
      const Duration(seconds: 2),
    );
    await tester.pumpAndSettle();

    expect(page.openName, open);
  });

  testWidgets('a diagonal drag on a field turns it and rolls none', (
    tester,
  ) async {
    final page = await Running.pump(tester);
    final open = page.openName;
    final before = page.stores.session.current!;

    await _flick(
      tester,
      _field(tester, 'Reps').center,
      const Offset(120, -100),
    );

    expect(page.openName, open);
    expect(find.text('7'), findsNothing);
    expect(before.id, page.workout.id);
  });

  for (final (label, value, way) in [
    ('Reps', 1.0, 140.0),
    ('Reps', 99.0, -140.0),
    ('Weight', 20.0, 140.0),
    ('Weight', 999.0, -140.0),
  ]) {
    testWidgets('a flick beyond the end of $label at $value rolls none', (
      tester,
    ) async {
      final page = await Running.pump(tester);
      final open = page.openName;
      tester
          .widget<NumberField>(
            find.byWidgetPredicate((w) => w is NumberField && w.label == label),
          )
          .onChanged(value);
      await tester.pumpAndSettle();

      await _flick(tester, _field(tester, label).center, Offset(0, way));

      expect(page.openName, open);
    });
  }

  testWidgets('the time and level of cardio are kept still too', (
    tester,
  ) async {
    final page = await Running.pump(
      tester,
      prepare: (stores) async {
        await stores.session.addExercise(catalogue(stores, 'Rowing machine'));
      },
    );
    await page.tap('Rowing machine');
    final level = _field(tester, 'Level');

    for (final from in [
      level.topCenter - const Offset(0, 10),
      Offset(level.left - 40, level.center.dy),
    ]) {
      await _flick(tester, from, const Offset(0, 140));
      expect(page.openName, 'Rowing machine', reason: '$from');
    }
  });

  testWidgets('a flick farther from the fields still rolls', (tester) async {
    final page = await Running.pump(tester);
    final open = page.openName;

    await _flick(
      tester,
      tester.getTopLeft(find.bySemanticsLabel('Current exercise')) +
          const Offset(60, 30),
      const Offset(0, -140),
    );

    expect(page.openName, isNot(open));
  });

  testWidgets('a drag up rolls to the next exercise', (tester) async {
    final motion = await _pump(tester);

    await _drag(tester, -150);

    expect(motion.aim, 2);
  });

  testWidgets('a twitch of the thumb rolls nothing', (tester) async {
    final motion = await _pump(tester);

    // Shorter than a flick, however fast.
    await tester.timedDrag(
      find.byType(WindowGestures),
      const Offset(0, -65),
      const Duration(milliseconds: 40),
    );
    await tester.pumpAndSettle();

    expect(motion.aim, 1);
  });

  testWidgets('does nothing while a row is moved', (tester) async {
    final motion = await _pump(tester, enabled: false);

    await _drag(tester, -150);

    expect(motion.aim, 1);
  });
}
