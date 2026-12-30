import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/dumbbells.dart';
import 'package:zenith/domain/exercise.dart';
import 'package:zenith/domain/plate_machine.dart';
import 'package:zenith/domain/profile.dart';
import 'package:zenith/domain/wording.dart';
import 'package:zenith/ui/training.dart';
import 'package:zenith/ui/training/dumbbell_picker.dart';
import 'package:zenith/ui/training/fading_edges.dart';
import 'package:zenith/ui/training/plate_picker.dart';
import 'package:zenith/ui/training/plates.dart';
import 'package:zenith/ui/training/stack_picker.dart';

import '../../helpers/redesign_checks.dart';

const _title = 'This machine takes plates';

Future<void> _show(
  WidgetTester tester,
  Equipment equipment, {
  bool loadsPlates = false,
  PlateMachine machine = PlateMachine.arm,
  ValueChanged<bool>? onLoadsPlates,
  Size size = referenceSize,
  double textScale = 1,
}) async {
  await pumpZ(
    tester,
    SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: ZWeightPicker(
        equipment: equipment,
        kg: 60,
        unit: WeightUnit.kg,
        loadsPlates: loadsPlates,
        machine: machine,
        onLoadsPlates: onLoadsPlates,
        onChanged: (_) {},
      ),
    ),
    size: size,
    textScale: textScale,
  );
  await tester.pumpAndSettle();
}

void main() {
  PlateRig rig(WidgetTester tester) =>
      tester.widget<PlatePicker>(find.byType(PlatePicker)).rig;

  testWidgets('a picked weight is handed on in kg, also in pounds', (
    tester,
  ) async {
    final picked = <double>[];
    await pumpZ(
      tester,
      SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: ZWeightPicker(
          equipment: Equipment.barbell,
          kg: 80 / weightIn(1, WeightUnit.lb),
          unit: WeightUnit.lb,
          onChanged: picked.add,
        ),
      ),
    );

    await tester.tap(find.bySemanticsLabel('Add two 45 lb plates'));

    expect(picked.single, closeTo(170 / weightIn(1, WeightUnit.lb), 1e-9));
  });

  testWidgets('there is one picker for each way to load', (tester) async {
    await _show(tester, Equipment.barbell);
    expect(rig(tester), PlateRig.bar);
    await _show(tester, Equipment.bodyweight);
    expect(rig(tester), PlateRig.belt);
    await _show(tester, Equipment.machine, loadsPlates: true);
    expect(rig(tester), PlateRig.machine);
    await _show(tester, Equipment.machine);
    expect(find.byType(StackPicker), findsOneWidget);
    await _show(tester, Equipment.cable);
    expect(find.byType(StackPicker), findsOneWidget);
    await _show(tester, Equipment.dumbbell);
    expect(find.byType(DumbbellPicker), findsOneWidget);
  });

  testWidgets('a bar on the floor takes plates on one end', (tester) async {
    await _show(tester, Equipment.barbell, machine: PlateMachine.floorBar);
    expect(rig(tester), PlateRig.oneEnd);

    await _show(
      tester,
      Equipment.machine,
      loadsPlates: true,
      machine: PlateMachine.legPress,
    );
    expect(
      tester.widget<PlatePicker>(find.byType(PlatePicker)).machine,
      PlateMachine.legPress,
    );
  });

  testWidgets('every machine has the switch, a cable has none', (tester) async {
    final chosen = <bool>[];
    await _show(tester, Equipment.machine, onLoadsPlates: chosen.add);
    await tester.tap(find.text(_title));
    expect(chosen, [true]);

    await _show(
      tester,
      Equipment.machine,
      loadsPlates: true,
      onLoadsPlates: chosen.add,
    );
    await tester.tap(find.text(_title));
    expect(chosen, [true, false]);

    await _show(tester, Equipment.cable, onLoadsPlates: chosen.add);
    expect(find.text(_title), findsNothing);
  });

  testWidgets('the switch stands above the picker', (tester) async {
    await _show(tester, Equipment.machine, onLoadsPlates: (_) {});

    expect(
      tester.getBottomLeft(find.text(_title)).dy,
      lessThan(tester.getTopLeft(find.byType(FadingEdges)).dy),
    );
  });

  testWidgets('every picker fits 320 with text twice as large', (tester) async {
    for (final equipment in Equipment.values) {
      for (final sled in [false, true]) {
        await _show(
          tester,
          equipment,
          loadsPlates: sled,
          onLoadsPlates: (_) {},
          size: const Size(320, 640),
          textScale: 2,
        );
        expect(tester.takeException(), isNull, reason: '$equipment $sled');
      }
    }
  });

  testWidgets('the dumbbells of the gym and the room are passed on', (
    tester,
  ) async {
    var opened = 0;
    final gym = Dumbbells.usual(WeightUnit.kg).withOwn(28.5);
    Future<void> show(Equipment equipment) => pumpZ(
      tester,
      ZWeightPicker(
        equipment: equipment,
        kg: 20,
        unit: WeightUnit.kg,
        onChanged: (_) {},
        dumbbells: gym,
        onDumbbells: () => opened++,
        room: 400,
      ),
    );

    await show(Equipment.dumbbell);
    final picker = tester.widget<DumbbellPicker>(find.byType(DumbbellPicker));
    expect((picker.dumbbells, picker.room), (gym, 400));
    await tester.tap(find.text('Your dumbbells'));
    expect(opened, 1);
    await show(Equipment.barbell);
    expect(tester.widget<PlatePicker>(find.byType(PlatePicker)).room, 400);
  });

  testWidgets('the switch takes some room from the stack', (tester) async {
    await pumpZ(
      tester,
      SingleChildScrollView(
        child: ZWeightPicker(
          equipment: Equipment.machine,
          kg: 60,
          unit: WeightUnit.kg,
          onChanged: (_) {},
          onLoadsPlates: (_) {},
          room: 300,
        ),
      ),
    );

    // Switch, stack and small weights together.
    expect(tester.getSize(find.byType(ZWeightPicker)).height, 300);
  });
}
