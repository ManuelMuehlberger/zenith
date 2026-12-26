import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/theme/palettes.dart';
import 'package:zenith/ui/solid/light.dart';
import 'package:zenith/ui/solid/space.dart';
import 'package:zenith/ui/training/machines/arm_machines.dart';
import 'package:zenith/ui/training/machines/lock_motion.dart';
import 'package:zenith/ui/training/machines/machine_kit.dart';
import 'package:zenith/ui/training/solid_plates.dart';

void main() {
  test('calf raise: the lever comes under the bar, then the bar rests', () {
    final model = CalfRaise.model();
    final lever = model.inFront!;
    const up = Vec(0, 1, 0);
    final motion = LockMotion()..open();
    final open = lever.pose(motion).direction(up);
    final high = model.groups.last.pose(motion).direction(up);
    motion.rest();

    expect((lever.pose(motion).direction(up) - open).length, greaterThan(.1));
    expect(
      (model.groups.last.pose(motion).direction(up) - high).length,
      greaterThan(.05),
    );
    expect(model.farPeg, isNotNull);
  });

  test('the arm sinks onto its stop and has one peg', () {
    final model = LoadedArm.model();
    final motion = LockMotion()..open();
    final high = model.peg.pose(motion).at.y;
    motion.rest();

    expect(high - model.peg.pose(motion).at.y, closeTo(.3, 1e-9));
    expect(model.farPeg, isNull);
    expect(model.floor, isNull);
  });

  test('calf raise: no pin runs through the middle of the knee pads', () {
    final steel = CalfRaise.model().groups.last.solids.parts.where(
      (part) => part.stuff == Parts.steel,
    );
    expect(steel, isNotEmpty);
    for (final pin in steel) {
      final sides = {
        for (final corner in pin.mesh.corners) pin.pose.point(corner).z > 0,
      };
      expect(sides, hasLength(1));
    }
  });

  test('in dark no part keeps the black rubber of light', () {
    for (final build in [CalfRaise.model, LoadedArm.model]) {
      Set<Stuff> stuffs(MachineModel model) => {
        for (final group in [...model.groups, ?model.inFront])
          for (final part in group.solids.parts) part.stuff,
      };
      final black = Parts.rubber(PickerTones.light);

      expect(stuffs(build()), contains(black));
      expect(stuffs(build(PickerTones.dark)), isNot(contains(black)));
      expect(
        stuffs(build(PickerTones.dark)),
        contains(Parts.rubber(PickerTones.dark)),
      );
    }
  });
}
