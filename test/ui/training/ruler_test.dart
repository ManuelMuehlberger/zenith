import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/ui/training.dart';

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

    testWidgets('without a callback is a picture', (tester) async {
      await pumpZ(
        tester,
        const ZRuler(
          value: 70,
          step: 1,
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
}
