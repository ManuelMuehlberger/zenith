import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/theme/zenith_tokens.dart';
import 'package:zenith/ui/controls.dart';

import '../../helpers/redesign_checks.dart';

/// A stepper from 0 to [max] that records the values it reaches.
Widget _stepper(List<int> reached, {int max = 10}) {
  var value = 0;
  return StatefulBuilder(
    builder: (context, setState) {
      void set(int next) => setState(() => reached.add(value = next));
      return ZStepper(
        value: '$value',
        lessLabel: 'Fewer sets',
        moreLabel: 'More sets',
        onLess: value == 0 ? null : () => set(value - 1),
        onMore: value == max ? null : () => set(value + 1),
      );
    },
  );
}

Finder _semantics(String label) => find.bySemanticsLabel(label);

void main() {
  testWidgets('a held stepper repeats after 400 ms, then every 80', (
    tester,
  ) async {
    final reached = <int>[];
    await pumpZ(tester, _stepper(reached));

    final hold = await tester.startGesture(
      tester.getCenter(_semantics('More sets')),
    );
    await tester.pump(const Duration(milliseconds: 390));
    expect(reached, isEmpty);
    await tester.pump(const Duration(milliseconds: 20));
    expect(reached, [1]);
    await tester.pump(const Duration(milliseconds: 80));
    await tester.pump(const Duration(milliseconds: 80));
    expect(reached, [1, 2, 3]);
    await hold.up();
    await tester.pump(const Duration(seconds: 1));
    expect(reached, [1, 2, 3]);
  });

  testWidgets('a held stepper stops at the end of the range', (tester) async {
    final reached = <int>[];
    await pumpZ(tester, _stepper(reached, max: 3));

    final hold = await tester.startGesture(
      tester.getCenter(_semantics('More sets')),
    );
    for (var tick = 0; tick < 20; tick++) {
      await tester.pump(const Duration(milliseconds: 80));
    }
    await hold.up();
    await tester.pumpAndSettle();

    expect(reached, [1, 2, 3]);
    expect(
      tester.getSemantics(_semantics('More sets')),
      isSemantics(isButton: true, hasEnabledState: true, isEnabled: false),
    );
  });

  testWidgets('in a list minus and plus have the same grey circle', (
    tester,
  ) async {
    await pumpZ(
      tester,
      ZStepper(
        value: '8',
        compact: true,
        lessLabel: 'Fewer reps',
        moreLabel: 'More reps',
        onLess: () {},
        onMore: () {},
      ),
    );

    BoxDecoration circle(String label) =>
        tester
                .widget<Container>(
                  find.descendant(
                    of: _semantics(label),
                    matching: find.byType(Container),
                  ),
                )
                .decoration!
            as BoxDecoration;
    final z = tester.element(find.byType(ZStepper)).z;
    for (final label in ['Fewer reps', 'More reps']) {
      expect(circle(label).color, z.page);
      expect(circle(label).boxShadow, isNull);
    }
  });

  testWidgets('a short tap steps once, with a light haptic', (tester) async {
    final haptics = <Object?>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'HapticFeedback.vibrate') {
          haptics.add(call.arguments);
        }
        return null;
      },
    );
    final reached = <int>[];
    await pumpZ(tester, _stepper(reached));

    await tester.tap(_semantics('More sets'));
    await tester.pumpAndSettle();

    expect(reached, [1]);
    expect(haptics, ['HapticFeedbackType.lightImpact']);
  });

  testWidgets('leaving while a stepper is held is harmless', (tester) async {
    final reached = <int>[];
    await pumpZ(tester, _stepper(reached));
    final hold = await tester.startGesture(
      tester.getCenter(_semantics('More sets')),
    );
    await tester.pump(const Duration(milliseconds: 500));

    await pumpZ(tester, const SizedBox());
    await hold.up();
    await tester.pump(const Duration(seconds: 1));

    expect(tester.takeException(), isNull);
  });

  testWidgets('its buttons are no black holes in a dark card', (tester) async {
    await pumpZ(
      tester,
      ZStepper(
        value: '8',
        lessLabel: 'Less',
        moreLabel: 'More',
        onLess: () {},
        onMore: () {},
      ),
      dark: true,
    );

    final buttons = tester
        .widgetList<Container>(find.byType(Container))
        .map((box) => box.decoration)
        .whereType<BoxDecoration>()
        .map((box) => box.color!.computeLuminance());
    expect(buttons, hasLength(2));
    expect(
      buttons,
      everyElement(greaterThan(ZColors.dark.card.computeLuminance())),
    );
  });

  testWidgets('a value that can be tapped is a button of its own', (
    tester,
  ) async {
    var tapped = 0;
    await pumpZ(
      tester,
      ZStepper(
        value: '8 to 12',
        lessLabel: 'Fewer reps',
        moreLabel: 'More reps',
        onLess: () {},
        onMore: () {},
        onValue: () => tapped++,
        valueLabel: '8 to 12 reps, change the range',
      ),
    );
    final value = _semantics('8 to 12 reps, change the range');

    await tester.tap(value);

    expect(tapped, 1);
    expect(tester.getSize(value).height, greaterThanOrEqualTo(44));
    await expectAccessibleTargets(tester);
  });
}
