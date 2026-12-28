import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/ui/training/number_field.dart';
import 'package:zenith/ui/training/number_wheel.dart';
import 'package:zenith/features/running/running_header.dart';
import 'package:zenith/features/running/running_workout_page.dart';
import 'package:zenith/features/running/value_panel.dart';
import 'package:zenith/features/running/workout_row.dart';
import 'package:zenith/theme/palettes.dart';
import 'package:zenith/theme/zenith_tokens.dart';

import '../../helpers/dark.dart';
import '../../helpers/letters.dart';
import '../../helpers/redesign_checks.dart';
import '../../features/running/running_harness.dart';

/// Where the field [label] lies, taken before anything is open.
Rect _field(WidgetTester tester, String label) =>
    tester.getRect(find.bySemanticsLabel(label));

Offset _arrows(Rect field) => field.centerRight - const Offset(24, 0);

Offset _number(Rect field) => field.centerLeft + const Offset(30, 0);

Future<void> _tapAt(WidgetTester tester, Offset at) async {
  await tester.tapAt(at);
  await tester.pumpAndSettle();
}

/// The open wheel.
final _wheel = find.descendant(
  of: find.byType(NumberWheel),
  matching: find.byType(TurnGestures),
);

/// Opens the wheel of the field [label] and gives its middle.
Future<Offset> _pin(WidgetTester tester, String label) async {
  await _tapAt(tester, _arrows(_field(tester, label)));
  return tester.getCenter(_wheel);
}

/// Everything that must not react while the wheel or a sheet is open.
Map<String, Offset> _below(WidgetTester tester) => {
  for (final (name, finder) in [
    ('Log set', find.textContaining('Log set')),
    ('a row', find.byType(WorkoutRow).last),
    ('a handle', find.byType(MoveHandle).last),
    ('the three dots', find.bySemanticsLabel('Exercise options')),
    ('Finish', find.text('Finish')),
    ('minimise', find.bySemanticsLabel('Minimise workout')),
    ('the header', find.byType(RunningHeader)),
  ])
    if (finder.evaluate().isNotEmpty) name: tester.getCenter(finder.first),
};

List<String> _state(Running page) => [
  page.openName,
  for (final exercise in page.workout.exercises)
    '${exercise.exercise.name} ${exercise.sets.map((s) => s.logged?.reps)}',
];

void main() {
  testWidgets('the wheel stays white, also when the phone turns dark', (
    tester,
  ) async {
    await Running.pump(tester);
    await _pin(tester, 'Weight');
    final wheel = find.descendant(
      of: _wheel,
      matching: find.byType(CustomPaint),
    );

    for (final (dark, z, art) in const [
      (false, ZColors.light, ZArt.light),
      (true, ZColors.dark, ZArt.dark),
    ]) {
      setPhoneDark(tester, dark: dark);
      await tester.pumpAndSettle();
      expect(z.paper.computeLuminance(), greaterThan(0.85));
      expect(
        wheel,
        paints
          ..something((method, _) => method == #drawShadow)
          ..rrect(color: z.paper)
          ..rrect(color: art.running.wheelBand),
      );
    }
  });

  for (final label in ['Weight', 'Reps']) {
    testWidgets('the arrows of $label open the wheel, not the sheet', (
      tester,
    ) async {
      await Running.pump(tester);

      await _pin(tester, label);
      await tester.pump(const Duration(seconds: 2));

      expect(_wheel, findsOneWidget);
      expect(find.byType(ValuePanel), findsNothing);
    });

    testWidgets('the number of $label opens the sheet', (tester) async {
      await Running.pump(tester);

      await _tapAt(tester, _number(_field(tester, label)));

      expect(find.byType(ValuePanel), findsOneWidget);
      expect(_wheel, findsNothing);
    });

    testWidgets('a long press on $label does nothing', (tester) async {
      await Running.pump(tester);
      final field = _field(tester, label);

      for (final at in [_number(field), _arrows(field)]) {
        await tester.longPressAt(at);
        await tester.pumpAndSettle();
      }

      expect(find.byType(ValuePanel), findsNothing);
      expect(find.byType(NumberWheel), findsNothing);
    });
  }

  testWidgets('stays open after a drag and a tap on a neighbour, and the '
      'turned value is logged', (tester) async {
    final page = await Running.pump(tester);
    final reps = _field(tester, 'Reps');
    final middle = await _pin(tester, 'Reps');

    // Two up, then one back by the value above.
    await tester.timedDragFrom(
      middle,
      const Offset(0, -96),
      const Duration(seconds: 1),
    );
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 2));
    expect(_wheel, findsOneWidget);
    await _tapAt(tester, middle - const Offset(0, 52));
    expect(_wheel, findsOneWidget);
    await _tapAt(tester, middle + const Offset(0, 52));
    expect(_wheel, findsOneWidget);
    await _tapAt(tester, middle - const Offset(0, 52));

    await _tapAt(tester, middle);
    expect(find.byType(NumberWheel), findsNothing);
    expect(find.byType(ValuePanel), findsNothing);
    final shown = tester
        .widgetList<NumberField>(find.byType(NumberField))
        .firstWhere((f) => f.label == 'Reps');
    await page.tap('Log set 2');
    expect(page.logged('Overhead press').last.reps, shown.value.round());
    expect(shown.value, 8);
    expect(reps.width, greaterThan(48));
  });

  testWidgets('a drag on the field still puts the wheel away', (tester) async {
    await Running.pump(tester);

    await tester.timedDragFrom(
      _arrows(_field(tester, 'Reps')),
      const Offset(0, -96),
      const Duration(seconds: 1),
    );
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 1));

    expect(find.byType(NumberWheel), findsNothing);
  });

  testWidgets('the passing wheel takes drags over all of it, no taps', (
    tester,
  ) async {
    final page = await Running.pump(tester);
    final reps = _field(tester, 'Reps');
    await tester.timedDragFrom(
      _number(reps),
      const Offset(0, -96),
      const Duration(seconds: 1),
    );
    await tester.pump(const Duration(milliseconds: 60));

    final wheel = tester.widget<TurnGestures>(_wheel);
    expect(wheel.behavior, HitTestBehavior.translucent);
    expect(wheel.onTapUp, isNull);
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 2));
    expect(find.byType(NumberWheel), findsNothing);
    expect(page.openName, 'Overhead press');
  });

  testWidgets('the level of cardio has the wheel too', (tester) async {
    final page = await Running.pump(
      tester,
      prepare: (stores) async =>
          stores.session.addExercise(catalogue(stores, 'Exercise bike')),
    );
    await page.tap('Exercise bike');

    await _pin(tester, 'Level');

    expect(_wheel, findsOneWidget);
    expect(find.byType(ValuePanel), findsNothing);
  });

  for (final open in ['wheel', 'sheet']) {
    Future<void> show(WidgetTester tester) async {
      final field = _field(tester, 'Reps');
      await _tapAt(tester, open == 'wheel' ? _arrows(field) : _number(field));
    }

    bool isOpen() => (open == 'wheel' ? _wheel : find.byType(ValuePanel))
        .evaluate()
        .isNotEmpty;

    testWidgets('a tap outside the $open only closes it', (tester) async {
      final page = await Running.pump(tester);
      final other = _field(tester, 'Weight');
      final before = _state(page);
      final places = {
        ..._below(tester),
        'the other field': _number(other),
        'its arrows': _arrows(other),
      };
      expect(places.length, 9);

      for (final MapEntry(key: name, value: at) in places.entries) {
        await show(tester);
        expect(isOpen(), isTrue, reason: name);

        await _tapAt(tester, at);
        await tester.pump(const Duration(seconds: 1));

        expect(isOpen(), isFalse, reason: name);
        expect(find.byType(ValuePanel), findsNothing, reason: name);
        expect(find.byType(NumberWheel), findsNothing, reason: name);
        expect(find.byType(BottomSheet), findsNothing, reason: name);
        expect(find.byType(RunningWorkoutPage), findsOneWidget, reason: name);
        expect(_state(page), before, reason: name);
      }
    });

    testWidgets('a drag outside the $open closes it and rolls nothing', (
      tester,
    ) async {
      final page = await Running.pump(tester);
      final before = _state(page);
      // Above the card, where no sheet lies.
      final row = tester.getCenter(find.byType(WorkoutRow).first);
      await show(tester);

      await tester.timedDragFrom(
        row,
        const Offset(0, 200),
        const Duration(milliseconds: 600),
      );
      await tester.pumpAndSettle();

      expect(isOpen(), isFalse);
      expect(_state(page), before);
      expect(page.openName, 'Overhead press');
    });

    testWidgets('back and Escape close the $open first', (tester) async {
      await Running.pump(tester);

      await show(tester);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(isOpen(), isFalse);
      expect(find.byType(RunningWorkoutPage), findsOneWidget);

      await show(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(isOpen(), isFalse);
    });

    testWidgets('screen readers find only the $open and "Close"', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await Running.pump(tester);

      await show(tester);

      expect(find.semantics.byLabel('Close'), findsAtLeast(1));
      expect(find.semantics.byLabel('Exercise options'), findsNothing);
      expect(find.semantics.byLabel('Minimise workout'), findsNothing);
      expect(find.semantics.byLabel('Weight'), findsNothing);
      semantics.dispose();
    });
  }

  for (final (size, textScale) in [
    (const Size(320, 568), 1.0),
    (const Size(320, 568), 2.0),
    (referenceSize, 1.0),
  ]) {
    for (final label in ['Weight', 'Reps']) {
      testWidgets('the wheel of $label fits ${size.width.round()} × '
          '${size.height.round()} at $textScale', (tester) async {
        await Running.pump(tester, size: size, textScale: textScale);

        await _pin(tester, label);

        final wheel = tester.getRect(_wheel);
        final header = tester.getRect(find.byType(RunningHeader));
        expect(tester.takeException(), isNull);
        expect(wheel.left, greaterThanOrEqualTo(0));
        expect(wheel.right, lessThanOrEqualTo(size.width));
        expect(wheel.top, greaterThanOrEqualTo(header.bottom));
        expect(wheel.bottom, lessThanOrEqualTo(size.height));
      });
    }
  }

  testWidgets('a turn takes few sizes of letters', (tester) async {
    await Running.pump(tester);
    final finger = await tester.startGesture(await _pin(tester, 'Weight'));
    final sizes = <int>{};
    for (var i = 0; i < 60; i++) {
      await finger.moveBy(const Offset(0, -2.3));
      await tester.pump(const Duration(milliseconds: 8));
      sizes.addAll([for (final letters in lettersOf(tester)) letters.size]);
    }
    await finger.up();
    await tester.pumpAndSettle();

    expect(sizes.length, inInclusiveRange(5, 26));
  });
}
