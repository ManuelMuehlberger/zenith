import 'package:flutter/gestures.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/theme/palettes.dart';
import 'package:zenith/ui/training.dart';

import '../../helpers/dark.dart';
import '../../helpers/redesign_checks.dart';
import 'parent.dart';

void main() {
  group('ruler', () {
    final ruler = find.byType(ZRuler);

    testWidgets('follows a drag, snaps, and takes a tap', (tester) async {
      final parent = Parent(78.4);
      await pumpZ(tester, parent.ruler(large: true));
      final ticks = countTicks(tester);

      await slowDrag(tester, ruler, const Offset(-29, 0));
      expect(parent.value, 78.6);
      expect(ticks, isNotEmpty);
      await tester.tapAt(tester.getCenter(ruler) - const Offset(60, 0));
      await tester.pumpAndSettle();
      expect(parent.value, 78.1);
    });

    testWidgets('a flick goes on and stops at the ends', (tester) async {
      final parent = Parent(21);
      await pumpZ(tester, parent.ruler());

      await tester.fling(ruler, const Offset(100, 0), 4000);
      await tester.pumpAndSettle();

      expect(parent.value, 20);
    });

    testWidgets('what passes the mark is said while it rolls', (tester) async {
      final semantics = tester.ensureSemantics();
      final parent = Parent(70);
      await pumpZ(tester, parent.ruler());
      final passed = <double>[];
      parent.rolling.addListener(() {
        if (parent.rolling.value case final value?) passed.add(value);
      });
      final ticks = countTicks(tester);

      await flickAndCatchRolling(tester);
      final stop = parent.value;
      final between = parent.rolling.value!;
      expect(between, lessThan(stop));
      expect(tester.getSemantics(ruler).value, plain(stop));
      await tester.pumpAndSettle();

      expect(parent.rolling.value, isNull);
      expect(parent.value, stop);
      expect(passed.last, stop);
      expect(passed, [...passed]..sort());
      expect(ticks.length, greaterThan(passed.toSet().length ~/ 2));
      semantics.dispose();
    });

    testWidgets('a finger catches the rolling ruler', (tester) async {
      final parent = Parent(70);
      await pumpZ(tester, parent.ruler());
      await flickAndCatchRolling(tester);
      final between = parent.rolling.value!;

      await tester.tap(ruler);
      await tester.pumpAndSettle();

      expect(parent.value, between);
      expect(parent.rolling.value, isNull);
    });

    testWidgets('a value from outside ends the rolling', (tester) async {
      final parent = Parent(70);
      await pumpZ(tester, parent.ruler());
      await flickAndCatchRolling(tester);

      parent.rebuild(() => parent.value = 90);
      await tester.pump();
      await tester.pump();

      expect(parent.rolling.value, isNull);
      await tester.pumpAndSettle();
    });

    testWidgets('with less motion nothing rolls', (tester) async {
      final parent = Parent(70);
      await pumpZ(tester, parent.ruler(), calm: true);

      await flickAndCatchRolling(tester);

      expect(parent.value, greaterThan(70));
      expect(parent.rolling.value, isNull);
    });

    testWidgets('a screen reader goes up and down', (tester) async {
      final semantics = tester.ensureSemantics();
      final parent = Parent(70);
      await pumpZ(tester, parent.ruler());
      final node = tester.getSemantics(ruler);
      expect(node.label, 'Body weight');
      expect(node.value, '70');

      for (final action in [
        SemanticsAction.increase,
        SemanticsAction.increase,
        SemanticsAction.decrease,
      ]) {
        node.owner!.performAction(node.id, action);
        await tester.pumpAndSettle();
      }

      expect(parent.reported, [70.1, 70.2, 70.1]);
      semantics.dispose();
    });

    testWidgets('steps from a value between two lines onto the lines', (
      tester,
    ) async {
      final parent = Parent(78.44);
      await pumpZ(tester, parent.ruler());

      await tester.tapAt(tester.getCenter(ruler) + const Offset(12, 0));
      await tester.pumpAndSettle();

      expect(parent.value, 78.5);
    });

    testWidgets('the first stop of a drag lies the way of the finger', (
      tester,
    ) async {
      // A mouse drags from the first pixels, long before half a line.
      for (final (dx, stop) in [(2.0, 78.4), (-2.0, 78.5)]) {
        final parent = Parent(dx > 0 ? 78.47 : 78.43);
        await tester.pumpWidget(const SizedBox());
        await pumpZ(tester, parent.ruler());

        final mouse = await tester.startGesture(
          tester.getCenter(ruler),
          kind: PointerDeviceKind.mouse,
        );
        await mouse.moveBy(Offset(dx, 0));
        await mouse.up();
        await tester.pumpAndSettle();

        expect(parent.value, stop, reason: '$dx');
      }
    });

    testWidgets('steps from an uneven weight onto the lines', (tester) async {
      final values = <double>[];
      await pumpZ(
        tester,
        ZRuler(
          value: 26.5,
          grid: const StepGrid(2.5, from: 25, coarse: 5),
          min: 0,
          max: 999,
          format: plain,
          label: 'Weight',
          onChanged: values.add,
        ),
      );

      await slowDrag(tester, ruler, const Offset(-24, 0));
      expect(values.last, 35);
      await slowDrag(tester, ruler, const Offset(48, 0));

      expect(values, everyElement(isIn([35, 30, 25, 22.5, 20])));
    });

    testWidgets('without a callback is a picture', (tester) async {
      await pumpZ(
        tester,
        const ZRuler(
          value: 70,
          grid: StepGrid(1),
          min: 20,
          max: 300,
          major: 10,
          format: plain,
          label: 'Body weight',
        ),
      );

      expect(
        find.descendant(of: ruler, matching: find.byType(GestureDetector)),
        findsNothing,
      );
      expect(tester.getSize(ruler).height, 96);
    });
  });

  testWidgets('its short lines follow the appearance', (tester) async {
    for (final dark in [false, true]) {
      await pumpZ(tester, inDark(Parent(70).ruler(), dark: dark));

      expect(
        tester.renderObject(
          find.descendant(
            of: find.byType(ZRuler),
            matching: find.byType(CustomPaint),
          ),
        ),
        paintsColour(
          (dark ? ChartTones.dark : ChartTones.light).wheelNeighbour,
        ),
      );
    }
  });
}
