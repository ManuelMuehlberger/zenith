import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/exercise.dart';
import 'package:zenith/domain/profile.dart';
import 'package:zenith/ui/haptics.dart';
import 'package:zenith/ui/training/choice_pill.dart';
import 'package:zenith/ui/training/fading_edges.dart';
import 'package:zenith/ui/training/stack_picker.dart';
import 'package:zenith/ui/training/stack_scene.dart';

import '../../helpers/redesign_checks.dart';

const lbInKg = 0.45359237;

class _Parent extends StatefulWidget {
  const _Parent({
    this.kg = 45,
    this.unit = WeightUnit.kg,
    this.equipment = Equipment.machine,
    this.room = double.infinity,
  });
  final double room;
  final double kg;
  final WeightUnit unit;
  final Equipment equipment;

  @override
  State<_Parent> createState() => _ParentState();
}

class _ParentState extends State<_Parent> {
  late double kg = widget.kg;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(20),
    child: StackPicker(
      equipment: widget.equipment,
      kg: kg,
      unit: widget.unit,
      room: widget.room,
      onChanged: (next) => setState(() => kg = next),
    ),
  );
}

double _kg(WidgetTester tester) =>
    tester.state<_ParentState>(find.byType(_Parent)).kg;

/// The middle of the plate that is [above] places above the pinned one. The
/// stack is drawn smaller than the drawing is.
Offset _plate(WidgetTester tester, double above) {
  final stack = tester.getRect(find.byType(FadingEdges));
  return stack.center - Offset(0, above * StackScene.pitch);
}

Future<void> _drag(WidgetTester tester, double plates) async {
  await tester.timedDragFrom(
    _plate(tester, 0),
    Offset(0, plates * StackScene.pitch),
    const Duration(seconds: 2),
  );
  await tester.pumpAndSettle();
}

StackScene _scene(WidgetTester tester) => tester
    .widgetList<CustomPaint>(find.byType(CustomPaint))
    .map((paint) => paint.painter)
    .whereType<StackScene>()
    .single;

void main() {
  testWidgets('a tap on a plate moves the pin', (tester) async {
    await pumpZ(tester, const _Parent());

    await tester.tapAt(_plate(tester, 3));
    await tester.pumpAndSettle();

    expect(_kg(tester), 30);
  });

  testWidgets('the small weights come on top of the pin', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpZ(tester, const _Parent());

    await tester.tap(find.bySemanticsLabel('+ 2.5'));
    await tester.pumpAndSettle();
    expect(_kg(tester), 47.5);
    await tester.tapAt(_plate(tester, 1));
    await tester.pumpAndSettle();
    expect(_kg(tester), 42.5);
    await tester.tap(find.bySemanticsLabel('Exact'));
    await tester.pumpAndSettle();
    expect(_kg(tester), 40);
    semantics.dispose();
  });

  testWidgets('the plates follow the finger', (tester) async {
    await pumpZ(tester, const _Parent());

    await _drag(tester, -2.2);
    expect(_kg(tester), 55);
    await _drag(tester, 3.2);
    expect(_kg(tester), 40);
    expect((_scene(tester).motion.at, _scene(tester).motion.pin), (7, 1));
  });

  testWidgets(
    'a flick clicks as the visible plate changes and a tap vibrates once',
    (tester) async {
      final felt = <Object?>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'HapticFeedback.vibrate') felt.add(call.arguments);
          return null;
        },
      );
      await pumpZ(tester, const _Parent());

      await tester.flingFrom(_plate(tester, 0), const Offset(0, -80), 1500);
      await tester.pumpAndSettle();

      expect(_kg(tester), inInclusiveRange(55, 65));
      expect(felt, isNotEmpty);
      expect(felt, everyElement('HapticFeedbackType.selectionClick'));
      felt.clear();
      await tester.tapAt(_plate(tester, 1));
      await tester.pumpAndSettle();
      expect(felt, hasLength(1));
    },
  );

  for (final calm in [false, true]) {
    testWidgets(
      'cable clicks track visible plates through reversals, calm $calm',
      (tester) async {
        await pumpZ(
          tester,
          const _Parent(equipment: Equipment.cable),
          calm: calm,
        );
        final original = Haptics.on;
        addTearDown(() => Haptics.on = original);
        final clicks = <int>[];
        int plate() => _scene(tester).motion.at.round();
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          (call) async {
            if (call.method == 'HapticFeedback.vibrate') clicks.add(plate());
            return null;
          },
        );
        var last = plate();
        final visible = <int>[];
        Future<void> frames() async {
          for (var i = 0; i < 45; i++) {
            await tester.pump(const Duration(milliseconds: 17));
            if (plate() != last && Haptics.on) visible.add(plate());
            last = plate();
            expect(clicks, visible);
          }
        }

        final finger = await tester.startGesture(_plate(tester, 0));
        await finger.moveBy(const Offset(0, -25));
        await finger.moveBy(const Offset(0, -80));
        await frames();
        expect(clicks, isNotEmpty);
        final high = last;
        await finger.moveBy(const Offset(0, 100));
        await frames();
        expect(last, lessThan(high));
        Haptics.on = false;
        await finger.moveBy(const Offset(0, -80));
        await finger.up();
        await frames();
      },
    );
  }

  testWidgets('the pin is out while a finger holds the stack', (tester) async {
    await pumpZ(tester, const _Parent());
    final finger = await tester.startGesture(_plate(tester, 0));
    await finger.moveBy(const Offset(0, 30));
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 17));
    }

    expect(_scene(tester).motion.pin, 0);
    await finger.up();
    await tester.pumpAndSettle();
    expect(_scene(tester).motion.pin, 1);
  });

  testWidgets('nothing moves when the phone asks for less motion', (
    tester,
  ) async {
    await pumpZ(tester, const _Parent(), calm: true);

    await tester.tapAt(_plate(tester, -1));
    await tester.pump();

    expect(_kg(tester), 50);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('a screen reader moves the pin a plate', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpZ(tester, const _Parent());
    final stack = tester.getSemantics(find.bySemanticsLabel('Weight stack'));

    expect(stack.value, '45 kg');
    expect(stack.increasedValue, '50 kg');
    expect(stack.decreasedValue, '40 kg');
    stack.owner!.performAction(stack.id, SemanticsAction.increase);
    await tester.pumpAndSettle();
    expect(_kg(tester), 50);
    semantics.dispose();
  });

  testWidgets('a heavy weight has as many plates as it needs', (tester) async {
    await pumpZ(tester, const _Parent(kg: 260));

    expect(_scene(tester).motion.at, 51);
    expect(_scene(tester).count, greaterThan(51));
  });

  testWidgets('pounds offer 2.5 and 5', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpZ(
      tester,
      const _Parent(
        kg: 50 * lbInKg,
        unit: WeightUnit.lb,
        equipment: Equipment.cable,
      ),
    );

    await tester.tap(find.bySemanticsLabel('+ 5'));
    await tester.pumpAndSettle();

    expect(_kg(tester), closeTo(55 * lbInKg, 1e-9));
    semantics.dispose();
  });

  testWidgets('fits 320 with large text', (tester) async {
    await pumpZ(
      tester,
      const _Parent(),
      size: const Size(320, 700),
      textScale: 2,
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
  });

  testWidgets('its buttons are large enough', (tester) async {
    await pumpZ(tester, const _Parent());

    await expectAccessibleTargets(tester);
  });

  testWidgets('down never goes up, and the pin reaches no plate', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    SemanticsNode node() =>
        tester.getSemantics(find.bySemanticsLabel('Weight stack'));
    Future<double> step(SemanticsAction action) async {
      node().owner!.performAction(node().id, action);
      await tester.pumpAndSettle();
      return _kg(tester);
    }

    await pumpZ(tester, const _Parent(kg: 5));
    expect(node().value, '5 kg');
    expect(node().decreasedValue, '0 kg');
    expect(await step(SemanticsAction.decrease), 0);
    expect(node().decreasedValue, '0 kg');
    expect(await step(SemanticsAction.decrease), 0);
    expect(await step(SemanticsAction.increase), 5);

    // Only a small weight, without a plate.
    await pumpZ(tester, const SizedBox());
    await pumpZ(tester, const _Parent(kg: 2.5));
    expect(node().decreasedValue, '2.5 kg');
    expect(await step(SemanticsAction.decrease), 2.5);

    // Between two plates.
    await pumpZ(tester, const SizedBox());
    await pumpZ(tester, const _Parent(kg: 7));
    expect(node().decreasedValue, '5 kg');
    expect(await step(SemanticsAction.decrease), 5);
    semantics.dispose();
  });

  testWidgets('a drag beyond the first plate takes all plates off', (
    tester,
  ) async {
    await pumpZ(tester, const _Parent(kg: 10));

    await _drag(tester, 3.2);
    expect(_kg(tester), 0);
    await _drag(tester, -1.2);
    expect(_kg(tester), 5);
  });

  testWidgets('a low stack keeps the pinned plate in the middle', (
    tester,
  ) async {
    await pumpZ(
      tester,
      const Align(
        alignment: Alignment.topCenter,
        child: _Parent(kg: 45, room: 220),
      ),
    );

    final stack = tester.getSize(find.byType(FadingEdges));
    expect(stack.height, lessThan(150));
    await tester.tapAt(_plate(tester, -1));
    await tester.pumpAndSettle();
    expect(_kg(tester), 50);
  });

  testWidgets('gets shorter to fit', (tester) async {
    await pumpZ(
      tester,
      const Align(
        alignment: Alignment.topCenter,
        child: _Parent(kg: 120, room: 330),
      ),
    );

    expect(
      tester.getSize(find.byType(StackPicker)).height,
      lessThanOrEqualTo(330),
    );
  });

  testWidgets('the small weight that is on is the chosen one', (tester) async {
    await pumpZ(tester, const _Parent(kg: 47.5));
    List<String> chosen() => [
      for (final pill in tester.widgetList<ChoicePill>(find.byType(ChoicePill)))
        if (pill.chosen) pill.label,
    ];

    expect(chosen(), ['+ 2.5']);
    await tester.tap(find.text('+ 1.25'));
    await tester.pumpAndSettle();
    expect(chosen(), ['+ 1.25']);
    expect(_kg(tester), 46.25);
  });
}
