import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/features/running/close_layer.dart';
import 'package:zenith/features/running/number_wheel.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/weight_step.dart';
import 'package:zenith/features/running/number_field.dart';
import 'package:zenith/domain/exercise.dart';
import 'package:zenith/theme/zenith_tokens.dart';

import '../../helpers/contrast.dart';
import '../../helpers/dark.dart';
import '../../helpers/redesign_checks.dart';

class _Field {
  var value = 8.0;
  var opened = 0;

  Future<void> pump(
    WidgetTester tester, {
    bool calm = false,
    bool hosted = false,
    double width = 160,
  }) {
    final field = StatefulBuilder(
      builder: (context, setState) => SizedBox(
        width: width,
        child: NumberField(
          value: value,
          grid: const StepGrid(1),
          min: 1,
          max: 10,
          unit: 'reps',
          label: 'Reps',
          height: 72,
          onChanged: (next) => setState(() => value = next),
          onOpen: () => opened++,
        ),
      ),
    );
    return pumpZ(
      tester,
      hosted ? CloseLayerHost(child: Center(child: field)) : field,
      calm: calm,
    );
  }
}

Future<TestGesture> _turn(WidgetTester tester, double way) async {
  final finger = await tester.startGesture(
    tester.getCenter(find.byType(NumberField)),
  );
  for (var i = 0; i < 4; i++) {
    await finger.moveBy(
      Offset(0, way / 4),
      timeStamp: Duration(milliseconds: 200 * (i + 1)),
    );
    await tester.pump(const Duration(milliseconds: 200));
  }
  return finger;
}

void main() {
  testWidgets('on dark it stays white with dark text', (tester) async {
    await pumpZ(
      tester,
      inDark(
        SizedBox(
          width: 160,
          child: NumberField(
            value: 8,
            grid: const StepGrid(1),
            min: 1,
            max: 10,
            unit: 'reps',
            label: 'Reps',
            height: 72,
            onChanged: (_) {},
            onOpen: () {},
          ),
        ),
      ),
    );

    final box = tester.widget<Container>(
      find.descendant(
        of: find.byType(NumberField),
        matching: find.byType(Container),
      ),
    );
    final ground = (box.decoration! as BoxDecoration).color!;
    expect(ground, ZColors.dark.paper);
    for (final text in ['8', 'reps']) {
      final color = tester.widget<Text>(find.text(text)).style!.color!;
      expect(contrastOf(color, ground), greaterThanOrEqualTo(4.5));
    }
  });

  testWidgets('dragging up turns one step per 48 px', (tester) async {
    final field = _Field();
    await field.pump(tester);

    final finger = await _turn(tester, -96);
    // The values around it show while it turns.
    expect(find.byType(CompositedTransformFollower), findsOneWidget);
    await finger.up(timeStamp: const Duration(seconds: 2));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 1));

    expect(field.value, 10);
    expect(find.byType(CompositedTransformFollower), findsNothing);
    expect(field.opened, 0);
  });

  testWidgets('a tap opens the sheet and turns nothing', (tester) async {
    final field = _Field();
    await field.pump(tester);

    await tester.tap(find.byType(NumberField));
    await tester.pumpAndSettle();

    expect((field.opened, field.value), (1, 8));
  });

  testWidgets('arrow keys turn it', (tester) async {
    final field = _Field();
    await field.pump(tester, calm: true);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();

    expect(field.value, 7);
  });

  testWidgets('tells a screen reader its value and steps', (tester) async {
    final semantics = tester.ensureSemantics();
    final field = _Field()..value = 10;
    await field.pump(tester);

    final node = tester.getSemantics(find.bySemanticsLabel('Reps'));

    expect(node.value, '10 reps');
    expect(node.decreasedValue, '9 reps');
    semantics.dispose();
  });

  testWidgets('weight added to the body has a plus', (tester) async {
    await pumpZ(
      tester,
      SizedBox(
        width: 180,
        child: NumberField(
          value: 12.5,
          grid: const StepGrid(2.5),
          min: 0,
          max: 100,
          unit: 'kg',
          equipment: Equipment.bodyweight,
          label: 'Weight',
          height: 72,
          onChanged: (_) {},
          onOpen: () {},
        ),
      ),
    );

    expect(find.text('+12.5'), findsOneWidget);
  });

  testWidgets('its arrows open the wheel, which stays', (tester) async {
    final field = _Field();
    await field.pump(tester, hosted: true);
    final at = tester.getRect(find.byType(NumberField)).centerRight;

    await tester.tapAt(at - const Offset(24, 0));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 2));

    expect(find.byType(NumberWheel), findsOneWidget);
    expect(field.opened, 0);
  });

  testWidgets('a long press does nothing', (tester) async {
    final field = _Field();
    await field.pump(tester, hosted: true);

    await tester.longPress(find.byType(NumberField));
    await tester.pumpAndSettle();

    expect((field.opened, field.value), (0, 8));
    expect(find.byType(NumberWheel), findsNothing);
  });

  testWidgets('the unit stays beside the number in a narrow field', (
    tester,
  ) async {
    await _Field().pump(tester, width: 117);

    final number = tester.getRect(find.text('8'));
    final unit = tester.getRect(find.text('reps'));
    expect(unit.center.dy, moreOrLessEquals(number.center.dy, epsilon: 4));
    expect(unit.left, greaterThan(number.right));
  });
}
