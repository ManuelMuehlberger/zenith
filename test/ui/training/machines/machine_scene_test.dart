import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/plate_machine.dart';
import 'package:zenith/domain/profile.dart';
import 'package:zenith/theme/palettes.dart';
import 'package:zenith/ui/solid/light.dart';
import 'package:zenith/ui/training/machines/lock_motion.dart';
import 'package:zenith/ui/training/machines/machine_kit.dart';
import 'package:zenith/ui/training/machines/machine_scene.dart';
import 'package:zenith/ui/training/plate_stack.dart';
import 'package:zenith/ui/training/solid_plates.dart';

import '../../../helpers/redesign_checks.dart';

MachineScene _scene(
  PlateMachine machine,
  List<double> load, {
  bool bothSides = true,
  LockMotion? motion,
}) {
  final model = modelOf(machine);
  final numbers = SolidNumbers();
  addTearDown(numbers.dispose);
  return MachineScene(
    model,
    SolidPlates(
      stack: PlateStack(
        wide: (weight) => SolidPlates.wide(weight, WeightUnit.kg),
        room: model.peg.room,
      )..show(load, still: true),
      unit: WeightUnit.kg,
      colours: PlateColours.zenith,
      numbers: numbers,
    ),
    motion ?? LockMotion(),
    bothSides: bothSides,
  );
}

void main() {
  test('a model is built once', () {
    for (final machine in PlateMachine.values) {
      expect(modelOf(machine), same(modelOf(machine)));
    }
  });

  for (final machine in PlateMachine.values) {
    testWidgets('${machine.name} is drawn empty, full and unlocked', (
      tester,
    ) async {
      final many = [...List.filled(12, 25.0), 20.0, 10.0, 5.0, 2.5, 1.25];
      for (final scene in [
        _scene(machine, []),
        _scene(machine, many, bothSides: false),
        _scene(machine, [20, 10], motion: LockMotion()..open()),
      ]) {
        await pumpZ(
          tester,
          CustomPaint(size: Size(280, scene.height), painter: scene),
          size: const Size(320, 640),
        );
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets('${machine.name} is drawn while plates come and go', (
      tester,
    ) async {
      final scene = _scene(machine, [20, 10]);
      final stack = scene.plates.stack;
      for (final load in [
        [20.0, 15.0, 10.0],
        [20.0],
        <double>[],
        [5.0],
      ]) {
        stack.show(load);
        for (var i = 0; stack.step(.3); i++) {
          await pumpZ(
            tester,
            CustomPaint(
              key: ValueKey((load.length, i)),
              size: Size(280, scene.height),
              painter: scene,
            ),
            size: const Size(320, 640),
          );
          expect(tester.takeException(), isNull);
        }
      }
    });

    test('${machine.name}: a touch finds each plate, and nothing beside', () {
      final scene = _scene(machine, [25, 5]);
      final found = {
        for (var x = 0.0; x < 390; x += 6)
          for (var y = 0.0; y < scene.height; y += 6)
            scene.plateAt(Offset(x, y)),
      };

      expect(found, {null, 0, 1});
      expect(scene.plateAt(const Offset(2, 2)), isNull);
    });

    test('${machine.name}: many plates stay in the picture', () {
      final scene = _scene(machine, List.filled(12, 25));
      final hits = [
        for (var x = 0.0; x < 390; x += 3)
          for (var y = 0.0; y < scene.height; y += 3)
            if (scene.plateAt(Offset(x, y)) != null) Offset(x, y),
      ];

      expect(hits, isNotEmpty);
      for (final hit in hits) {
        expect(hit.dx, inExclusiveRange(1, 388));
        expect(hit.dy, inExclusiveRange(1, scene.height - 2));
      }
    });
  }

  test('each appearance has a model with its own rubber', () {
    final light = modelOf(PlateMachine.legPress);
    final dark = modelOf(PlateMachine.legPress, PickerTones.dark);

    expect(dark, isNot(same(light)));
    expect(dark, same(modelOf(PlateMachine.legPress, PickerTones.dark)));
    bool has(MachineModel model, Stuff stuff) => model.groups.any(
      (group) => group.solids.parts.any((part) => part.stuff == stuff),
    );
    expect(has(dark, Parts.rubber(PickerTones.dark)), isTrue);
    expect(has(dark, Parts.rubber(PickerTones.light)), isFalse);
    expect(has(light, Parts.rubber(PickerTones.light)), isTrue);
  });
}
