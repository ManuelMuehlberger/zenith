import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/plate_machine.dart';
import 'package:zenith/domain/profile.dart';
import 'package:zenith/theme/palettes.dart';
import 'package:zenith/ui/close_layer.dart';
import 'package:zenith/ui/training/bar_scene.dart';
import 'package:zenith/ui/training/machines/machine_scene.dart';
import 'package:zenith/ui/training/plate_face.dart';
import 'package:zenith/ui/training/plate_picker.dart';
import 'package:zenith/ui/training/plates.dart';

import '../../helpers/redesign_checks.dart';

const lbInKg = 0.45359237;

/// A page that keeps the weight and the tapped plates, as the workout does.
class _Parent extends StatefulWidget {
  const _Parent(
    this.rig, {
    required this.kg,
    this.off = const [],
    this.machine = PlateMachine.arm,
    this.plates,
    this.unit = WeightUnit.kg,
  });
  final WeightUnit unit;
  final PlateRig rig;
  final double kg;
  final List<double> off;
  final PlateMachine machine;
  final List<double>? plates;

  @override
  State<_Parent> createState() => _ParentState();
}

class _ParentState extends State<_Parent> {
  late double kg = widget.kg;
  late List<double>? plates = widget.plates;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(20),
    child: PlatePicker(
      rig: widget.rig,
      machine: widget.machine,
      kg: kg,
      unit: widget.unit,
      off: widget.off,
      kept: plates,
      onPlates: (next) => plates = next,
      onChanged: (next) => setState(() => kg = next),
    ),
  );
}

_ParentState _state(WidgetTester tester) => tester.state(find.byType(_Parent));

BarScene _bar(WidgetTester tester) => tester
    .widgetList<CustomPaint>(find.byType(CustomPaint))
    .map((paint) => paint.painter)
    .whereType<BarScene>()
    .single;

MachineScene _machine(WidgetTester tester) => tester
    .widgetList<CustomPaint>(find.byType(CustomPaint))
    .map((paint) => paint.painter)
    .whereType<MachineScene>()
    .single;

Future<void> _tap(WidgetTester tester, String label) async {
  await tester.tap(find.bySemanticsLabel(label));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('plates stay as they were tapped', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpZ(tester, const _Parent(PlateRig.bar, kg: 20));

    for (var i = 0; i < 3; i++) {
      await _tap(tester, 'Add two 10 kg plates');
    }

    expect(_state(tester).kg, 80);
    expect(_state(tester).plates, [10, 10, 10]);
    expect(find.text('10, 10 and 10 on each side, bar 20 kg'), findsOneWidget);
    await _tap(tester, 'Take the outer plates off');
    expect(_state(tester).plates, [10, 10]);
    expect(_state(tester).kg, 60);
    semantics.dispose();
  });

  testWidgets(
    'the plates are grouped by size, and only the new one slides in',
    (tester) async {
      final semantics = tester.ensureSemantics();
      await pumpZ(tester, const _Parent(PlateRig.bar, kg: 20));
      await _tap(tester, 'Add two 20 kg plates');
      await _tap(tester, 'Add two 10 kg plates');

      await tester.tap(find.bySemanticsLabel('Add two 20 kg plates'));
      await tester.pump();

      final shown = _bar(tester).plates.stack.all;
      expect([for (final plate in shown) plate.weight], [20, 20, 10]);
      // The second 20, not the 10 that makes room.
      expect([for (final plate in shown) plate.grown], [1, 0, 1]);
      await tester.pumpAndSettle();
      expect(_state(tester).plates, [20, 20, 10]);
      expect(
        find.text('20, 20 and 10 on each side, bar 20 kg'),
        findsOneWidget,
      );
      await _tap(tester, 'Take the outer plates off');
      expect(_state(tester).plates, [20, 20]);
      semantics.dispose();
    },
  );

  testWidgets('a tap on a plate takes that one off', (tester) async {
    await pumpZ(tester, const _Parent(PlateRig.bar, kg: 80));
    final semantics = tester.ensureSemantics();
    await _tap(tester, 'Add two 5 kg plates');
    expect(_state(tester).plates, [25, 5, 5]);
    final scene = _bar(tester);
    final picture = tester.getRect(
      find.bySemanticsLabel('Take the outer plates off'),
    );
    // Places where only the large plate behind the small ones is.
    final behind = [
      for (var y = 0.0; y < picture.height; y += 4)
        if (scene.plateAt(scene.inside(Offset(175, y), picture.size)) == 0)
          Offset(175, y),
    ];

    await tester.tapAt(picture.topLeft + behind.first);
    await tester.pumpAndSettle();

    expect(_state(tester).plates, [5, 5]);
    expect(_state(tester).kg, 40);
    // Beside the plates nothing happens.
    await tester.tapAt(picture.topLeft + const Offset(4, 4));
    await tester.pumpAndSettle();
    expect(_state(tester).kg, 40);
    semantics.dispose();
  });

  testWidgets('the drawings get smaller to fit', (tester) async {
    for (final (rig, least) in [
      (PlateRig.bar, 302),
      (PlateRig.belt, 332),
      (PlateRig.machine, 280),
    ]) {
      await pumpZ(tester, const SizedBox());
      await pumpZ(
        tester,
        Align(
          alignment: Alignment.topCenter,
          child: PlatePicker(
            rig: rig,
            kg: 40,
            unit: WeightUnit.kg,
            off: const [15],
            room: least.toDouble(),
            onChanged: (_) {},
          ),
        ),
      );
      expect(
        tester.getSize(find.byType(PlatePicker)).height,
        lessThanOrEqualTo(least),
      );
    }
  });

  testWidgets('six buttons stay in one row on a small phone', (tester) async {
    await pumpZ(
      tester,
      const _Parent(PlateRig.machine, kg: 40, off: [15]),
      size: const Size(360, 740),
    );

    final buttons = [
      for (var i = 0; i < 6; i++) tester.getRect(find.byType(PlateFace).at(i)),
    ];
    expect({for (final button in buttons) button.top}, hasLength(1));
    expect(buttons.first.width, greaterThanOrEqualTo(48));
  });

  testWidgets('15 kg is offered once it is switched on', (tester) async {
    final semantics = tester.ensureSemantics();
    final off = const Profile(name: 'Alex').platesOffKg;
    await pumpZ(tester, _Parent(PlateRig.bar, kg: 50, off: off));

    expect(find.bySemanticsLabel('Add two 15 kg plates'), findsNothing);
    expect(find.text('10 and 5 on each side, bar 20 kg'), findsOneWidget);
    // A new page, so that nothing of the one before is left.
    await tester.pumpWidget(const SizedBox());
    await pumpZ(tester, const _Parent(PlateRig.machine, kg: 0));
    await _tap(tester, 'Add two 15 kg plates');
    expect(_state(tester).kg, 30);
    semantics.dispose();
  });

  for (final (width, off, rows) in [
    (358.0, <double>[], [4, 3]),
    (288.0, <double>[], [4, 3]),
    (358.0, <double>[15], [6]),
    (288.0, <double>[15], [3, 3]),
  ]) {
    testWidgets('${7 - off.length} buttons in $rows at $width wide', (
      tester,
    ) async {
      await pumpZ(
        tester,
        _Parent(PlateRig.bar, kg: 20, off: off),
        // The page has 20 on both sides of the picker.
        size: Size(width + 40, 800),
      );

      final buttons = [
        for (var i = 0; i < 7 - off.length; i++)
          tester.getRect(find.byType(PlateFace).at(i)),
      ];
      final tops = {for (final button in buttons) button.top};
      expect([
        for (final top in tops) buttons.where((b) => b.top == top).length,
      ], rows);
      for (final button in buttons) {
        expect(button.width, greaterThanOrEqualTo(48));
        expect(button.width, buttons.first.width);
      }
      for (final top in tops) {
        final row = buttons.where((b) => b.top == top);
        expect(
          (row.first.left + row.last.right) / 2,
          closeTo(width / 2 + 20, 0.5),
        );
      }
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('the empty bar says so', (tester) async {
    await pumpZ(tester, const _Parent(PlateRig.bar, kg: 20));

    expect(find.text('No plates, bar 20 kg'), findsOneWidget);
  });

  testWidgets('a lighter bar is not called 20 kg', (tester) async {
    await pumpZ(tester, const _Parent(PlateRig.bar, kg: 10));

    expect(find.text('Lighter than the 20 kg bar'), findsOneWidget);
  });

  testWidgets('an empty bar of the other unit is named as it was used', (
    tester,
  ) async {
    await pumpZ(
      tester,
      const _Parent(PlateRig.bar, kg: 20, unit: WeightUnit.lb),
    );
    expect(find.text('No plates, bar 20 kg'), findsOneWidget);

    // A new picker, not the one above with its weight.
    await pumpZ(tester, const SizedBox.shrink());
    await pumpZ(tester, const _Parent(PlateRig.oneEnd, kg: 45 * lbInKg));
    expect(find.text('No plates, bar 45 lb'), findsOneWidget);
  });

  testWidgets('another light weight in pounds is under the bar', (
    tester,
  ) async {
    await pumpZ(
      tester,
      const _Parent(PlateRig.bar, kg: 15, unit: WeightUnit.lb),
    );

    expect(find.text('Lighter than the 45 lb bar'), findsOneWidget);
  });

  testWidgets('a plate that is switched off is not offered', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpZ(
      tester,
      const _Parent(PlateRig.bar, kg: 70, off: [25, 2.5, 1.25]),
    );

    expect(find.bySemanticsLabel('Add two 25 kg plates'), findsNothing);
    expect(find.bySemanticsLabel('Add two 20 kg plates'), findsOneWidget);
    expect(find.text('20 and 5 on each side, bar 20 kg'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('a machine has no bar and counts both sides', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpZ(tester, const _Parent(PlateRig.machine, kg: 140));

    await _tap(tester, 'Add two 10 kg plates');

    expect(_state(tester).kg, 160);
    expect(find.textContaining('each side'), findsNothing);
    semantics.dispose();
  });

  testWidgets('one side keeps the plates and counts them once', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpZ(tester, const _Parent(PlateRig.machine, kg: 60));
    expect(_machine(tester).bothSides, isTrue);

    await _tap(tester, 'One side');
    expect(_state(tester).kg, 30);
    expect(_state(tester).plates, [25, 5]);
    expect(_machine(tester).bothSides, isFalse);

    await _tap(tester, 'Add a 10 kg plate');
    expect(_state(tester).kg, 40);
    await _tap(tester, 'Take the last plate off');
    expect(_state(tester).plates, [25, 10]);
    await _tap(tester, 'Both sides');
    expect(_state(tester).kg, 70);
    semantics.dispose();
  });

  testWidgets('a weight that no plates make stays when the side changes', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await pumpZ(tester, const _Parent(PlateRig.machine, kg: 61));

    await _tap(tester, 'One side');

    expect(_state(tester).kg, 61);
    semantics.dispose();
  });

  testWidgets('the tapped plates tell that one side is loaded', (tester) async {
    await pumpZ(
      tester,
      const _Parent(PlateRig.machine, kg: 40, plates: [20, 20]),
    );
    expect(_machine(tester).bothSides, isFalse);

    await pumpZ(tester, const SizedBox());
    await pumpZ(tester, const _Parent(PlateRig.machine, kg: 40, plates: [20]));
    expect(_machine(tester).bothSides, isTrue);
  });

  testWidgets('a machine goes into its lock when the picker opens', (
    tester,
  ) async {
    const picker = _Parent(
      PlateRig.machine,
      kg: 100,
      machine: PlateMachine.hackSquat,
    );
    final sheet = AnimationController(vsync: tester);
    addTearDown(sheet.dispose);
    await pumpZ(tester, CloseLayerShown(animation: sheet, child: picker));
    expect(_machine(tester).motion.part(0, 1), lessThan(.1));
    expect(tester.hasRunningAnimations, isFalse);

    // It waits until the sheet is up.
    sheet.value = 1;

    await tester.pumpAndSettle();
    expect(_machine(tester).motion.part(0, 1), 1);
  });

  testWidgets('with less motion it is locked from the start', (tester) async {
    await pumpZ(
      tester,
      const _Parent(PlateRig.machine, kg: 100, machine: PlateMachine.legPress),
      calm: true,
    );

    expect(_machine(tester).motion.part(0, 1), 1);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('another machine is shown at once', (tester) async {
    await pumpZ(
      tester,
      const _Parent(PlateRig.machine, kg: 60, machine: PlateMachine.smith),
    );
    // Its bar has two ends, so nothing asks for the side.
    expect(find.text('One side'), findsNothing);
    expect(find.text('25 and 5 on each side, bar not counted'), findsOneWidget);

    await pumpZ(
      tester,
      const _Parent(PlateRig.machine, kg: 60, machine: PlateMachine.calfRaise),
    );
    expect(find.text('One side'), findsOneWidget);
    expect(_machine(tester).model, modelOf(PlateMachine.calfRaise));
  });

  testWidgets('a bar on the floor counts the bar and one end', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpZ(
      tester,
      const _Parent(PlateRig.oneEnd, kg: 20, machine: PlateMachine.floorBar),
    );
    expect(find.text('No plates, bar 20 kg'), findsOneWidget);

    await _tap(tester, 'Add a 20 kg plate');
    await _tap(tester, 'Add a 5 kg plate');

    expect(_state(tester).kg, 45);
    expect(find.text('20 and 5 on the end, bar 20 kg'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('a tap takes a plate off a machine', (tester) async {
    await pumpZ(
      tester,
      const _Parent(PlateRig.machine, kg: 60, machine: PlateMachine.legPress),
    );
    await tester.pumpAndSettle();
    final semantics = tester.ensureSemantics();
    await tester.pump();
    final scene = _machine(tester);
    final picture = tester.getRect(
      find.bySemanticsLabel('Take the outer plates off'),
    );
    final inner = [
      for (var y = 0.0; y < picture.height; y += 4)
        for (var x = 0.0; x < picture.width; x += 4)
          if (scene.plateAt(scene.inside(Offset(x, y), picture.size)) == 0)
            Offset(x, y),
    ];

    await tester.tapAt(picture.topLeft + inner.first);
    await tester.pumpAndSettle();

    expect(_state(tester).plates, [5]);
    expect(_state(tester).kg, 10);
    semantics.dispose();
  });

  testWidgets('every machine fits 320 with large text', (tester) async {
    for (final machine in PlateMachine.values) {
      final rig = machine == PlateMachine.floorBar
          ? PlateRig.oneEnd
          : PlateRig.machine;
      await pumpZ(tester, const SizedBox());
      await pumpZ(
        tester,
        SingleChildScrollView(child: _Parent(rig, kg: 100, machine: machine)),
        size: const Size(320, 700),
        textScale: 2,
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('a belt starts at 0 and takes single plates', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpZ(tester, const _Parent(PlateRig.belt, kg: 0));

    await _tap(tester, 'Add a 10 kg plate');
    await _tap(tester, 'Add a 2.5 kg plate');

    expect(_state(tester).kg, 12.5);
    expect(find.text('Your body weight is not included'), findsOneWidget);
    // A screen reader touches no plate, so the last one goes.
    final node = tester.getSemantics(
      find.bySemanticsLabel('Take the last plate off'),
    );
    node.owner!.performAction(node.id, SemanticsAction.tap);
    await tester.pumpAndSettle();
    expect(_state(tester).kg, 10);
    semantics.dispose();
  });

  testWidgets('stops at the most that can be written', (tester) async {
    final values = <double>[];
    await pumpZ(
      tester,
      PlatePicker(
        rig: PlateRig.bar,
        kg: 995 * lbInKg,
        unit: WeightUnit.lb,
        onChanged: values.add,
      ),
    );

    await tester.tap(find.text('45'));

    expect(values, isEmpty);
  });

  testWidgets('buttons are large enough on 320, and large text fits', (
    tester,
  ) async {
    await pumpZ(tester, const _Parent(PlateRig.bar, kg: 100));
    await expectAccessibleTargets(tester);

    await pumpZ(
      tester,
      const _Parent(PlateRig.belt, kg: 40),
      size: const Size(320, 700),
      textScale: 2,
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('machine and plates follow a change of appearance', (
    tester,
  ) async {
    Widget picker() => PlatePicker(
      kg: 140,
      unit: WeightUnit.kg,
      rig: PlateRig.machine,
      machine: PlateMachine.legPress,
      onChanged: (_) {},
    );
    await pumpZ(tester, picker(), calm: true);
    expect(_machine(tester).plates.tones, PickerTones.light);

    await pumpZ(tester, picker(), calm: true, dark: true);
    await tester.pumpAndSettle();
    expect(_machine(tester).plates.tones, PickerTones.dark);
    expect(
      _machine(tester).model,
      modelOf(PlateMachine.legPress, PickerTones.dark),
    );
  });
}
