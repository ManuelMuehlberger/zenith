import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/ui/training.dart';

import '../../helpers/redesign_checks.dart';
import 'parent.dart';

/// Taps the wheel [dy] below its top.
Future<void> _tapWheel(WidgetTester tester, double dy) async {
  final wheel = tester.getRect(find.byType(NumberWheel));
  await tester.tapAt(Offset(wheel.center.dx, wheel.top + dy));
  await tester.pumpAndSettle();
}

void main() {
  group('number wheel', () {
    final wheel = find.byType(NumberWheel);

    testWidgets('follows a drag of 1, 2.4 and 10 steps and snaps', (
      tester,
    ) async {
      final parent = Parent(20);
      await pumpZ(tester, parent.wheel());
      final ticks = countTicks(tester);

      await slowDrag(tester, wheel, const Offset(0, -48));
      expect(parent.value, 21);
      expect(ticks, ['HapticFeedbackType.lightImpact']);
      await slowDrag(tester, wheel, const Offset(0, -115.2));
      expect(parent.value, 23);
      await slowDrag(tester, wheel, const Offset(0, 480));
      expect(parent.value, 13);
      expect(ticks, hasLength(13));
    });

    testWidgets('a flick goes on, and stops at the minimum', (tester) async {
      final parent = Parent(20);
      await pumpZ(tester, parent.wheel());

      await tester.fling(wheel, const Offset(0, -96), 1500);
      await tester.pumpAndSettle();
      expect(parent.value, greaterThan(24));

      await tester.fling(wheel, const Offset(0, 144), 6000);
      await tester.pumpAndSettle();
      await tester.fling(wheel, const Offset(0, 144), 6000);
      await tester.pumpAndSettle();
      expect(parent.value, 1);
      expect(parent.reported, everyElement(greaterThanOrEqualTo(1)));
    });

    testWidgets('a touch stops a flick without opening the sheet', (
      tester,
    ) async {
      final parent = Parent(20);
      await pumpZ(tester, parent.wheel(max: 100));

      await tester.fling(wheel, const Offset(0, -96), 5000);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      final end = parent.value;
      await tester.tap(wheel);
      await tester.pumpAndSettle();

      expect(parent.value, lessThan(end));
      expect(parent.opened, 0);
      await tester.tap(wheel);
      expect(parent.opened, 1);
    });

    testWidgets('a tap on a neighbour moves there, the middle opens', (
      tester,
    ) async {
      final parent = Parent(8);
      await pumpZ(tester, parent.wheel());

      await _tapWheel(tester, 122);
      await _tapWheel(tester, 122);
      await _tapWheel(tester, 26);
      await _tapWheel(tester, 74);

      expect(parent.reported, [9, 10, 9]);
      expect(parent.opened, 1);
    });

    testWidgets('quick taps add up', (tester) async {
      final parent = Parent(8);
      await pumpZ(tester, parent.wheel());
      final rect = tester.getRect(wheel);

      for (var i = 0; i < 3; i++) {
        await tester.tapAt(rect.bottomCenter - const Offset(0, 20));
        await tester.pump(const Duration(milliseconds: 40));
      }
      await tester.pumpAndSettle();

      expect(parent.value, 11);
    });

    testWidgets('steps from an uneven value onto the grid', (tester) async {
      final parent = Parent(132.5);
      await pumpZ(tester, parent.wheel(step: 5, min: 0, max: 999));

      await _tapWheel(tester, 122);
      expect(parent.value, 135);
      await _tapWheel(tester, 122);
      expect(parent.value, 140);
      // The uneven value is gone once the wheel has left it.
      await _tapWheel(tester, 26);
      await _tapWheel(tester, 26);
      expect(parent.value, 130);
    });

    testWidgets('goes down from an uneven value and ends at the minimum', (
      tester,
    ) async {
      final parent = Parent(6);
      await pumpZ(tester, parent.wheel(step: 2.5, min: 0, max: 500));

      await _tapWheel(tester, 26);
      expect(parent.value, 5);
      await slowDrag(tester, wheel, const Offset(0, 480));
      expect(parent.value, 0);
      await _tapWheel(tester, 122);
      expect(parent.value, 2.5);
    });

    testWidgets('a drag from an uneven value reaches round ones only', (
      tester,
    ) async {
      final parent = Parent(132.5);
      await pumpZ(tester, parent.wheel(step: 5, min: 0, max: 999));

      await slowDrag(tester, wheel, const Offset(0, -96));

      expect(parent.reported, [135, 140]);
    });

    testWidgets('a screen reader goes up and down', (tester) async {
      final semantics = tester.ensureSemantics();
      final parent = Parent(2);
      await pumpZ(tester, parent.wheel());
      final node = tester.getSemantics(wheel);
      final ticks = countTicks(tester);
      expect(
        node,
        matchesSemantics(
          label: 'Reps',
          value: '2',
          increasedValue: '3',
          decreasedValue: '1',
          hasIncreaseAction: true,
          hasDecreaseAction: true,
          hasTapAction: true,
        ),
      );

      node.owner!.performAction(node.id, SemanticsAction.decrease);
      await tester.pumpAndSettle();

      expect(parent.value, 1);
      expect(ticks, hasLength(1));
      expect(
        tester
            .getSemantics(wheel)
            .getSemanticsData()
            .hasAction(SemanticsAction.decrease),
        isFalse,
      );
      semantics.dispose();
    });

    testWidgets('does not jump when the parent rebuilds during a drag', (
      tester,
    ) async {
      final parent = Parent(20);
      await pumpZ(tester, parent.wheel());

      final finger = await tester.startGesture(tester.getCenter(wheel));
      await finger.moveBy(const Offset(0, -30));
      await finger.moveBy(const Offset(0, -30));
      parent.rebuild(() {});
      await tester.pump();
      await finger.moveBy(const Offset(0, -36));
      await tester.pump(const Duration(seconds: 1));
      await finger.up();
      await tester.pumpAndSettle();

      expect(parent.reported, [21, 22]);
    });

    testWidgets('goes on from a value set from outside', (tester) async {
      final parent = Parent(8);
      await pumpZ(tester, parent.wheel());
      final ticks = countTicks(tester);

      parent.rebuild(() => parent.value = 12);
      await tester.pump();
      expect(tester.hasRunningAnimations, isTrue);
      await tester.pumpAndSettle();
      await _tapWheel(tester, 122);

      expect(parent.reported, [13]);
      expect(ticks, hasLength(1));
    });

    testWidgets('jumps without motion when the phone asks for it', (
      tester,
    ) async {
      final parent = Parent(8);
      await pumpZ(tester, parent.wheel(), calm: true);

      parent.rebuild(() => parent.value = 12);
      await tester.pump();
      expect(tester.hasRunningAnimations, isFalse);
      await tester.tapAt(
        tester.getRect(wheel).bottomCenter - const Offset(0, 20),
      );
      await tester.pump();

      expect(parent.value, 13);
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('wins over the page scrolling behind it', (tester) async {
      final parent = Parent(8);
      final page = ScrollController();
      addTearDown(page.dispose);
      await pumpZ(
        tester,
        ListView(
          controller: page,
          children: [parent.wheel(), const SizedBox(height: 2000)],
        ),
      );

      await slowDrag(tester, wheel, const Offset(0, -96));

      expect(parent.value, 10);
      expect(page.offset, 0);
    });
  });
}
