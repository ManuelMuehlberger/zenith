import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/theme/palettes.dart';
import 'package:zenith/ui/solid/light.dart';
import 'package:zenith/ui/solid/space.dart';
import 'package:zenith/ui/training/machines/bar_machines.dart';
import 'package:zenith/ui/training/machines/lock_motion.dart';
import 'package:zenith/ui/training/machines/machine_kit.dart';
import 'package:zenith/ui/training/solid_plates.dart';

void main() {
  test('Smith machine: the catches turn before the bar lies in the hooks', () {
    final [_, shaft, ...catches] = SmithMachine.model().groups;
    expect(catches, hasLength(2));
    final rest = LockMotion();
    final low = shaft.pose(rest).at.y;
    final closed = catches.first.pose(rest).direction(const Vec(1, 0, 0));

    final motion = LockMotion()..open();
    expect(shaft.pose(motion).at.y, greaterThan(low + .3));
    var way = 0;
    while (motion.part(.5, .85) == 0) {
      motion.step();
      expect(++way, lessThan(100));
    }

    // Nearly turned while the bar is still up.
    expect(shaft.pose(motion).at.y, greaterThan(low + .4));
    final turned = catches.first.pose(motion).direction(const Vec(1, 0, 0));
    expect(turned.dot(closed), greaterThan(.9));
  });

  test('Smith machine: the plates hang on the bar', () {
    final model = SmithMachine.model();
    final motion = LockMotion()..open();

    expect(model.peg.pose(motion).same(model.groups[1].pose(motion)), isTrue);
    expect(model.goesOn, isTrue);
  });

  test('the bar on the floor has a clip and no lock', () {
    final model = FloorBar.model();
    final motion = LockMotion()..open();
    final open = model.groups.last.pose(motion);
    motion.rest();

    expect(model.groups.last.pose(motion).same(open), isTrue);
    expect(model.peg.clip, isTrue);
    expect(model.farPeg, isNull);
    // Its free end is higher than the one in the holder.
    expect(model.peg.pose(motion).at.y, greaterThan(open.at.y + 1));
    motion
      ..push()
      ..step();
    expect(
      model.peg.pose(motion).at.y,
      lessThan(FloorBar.model().peg.pose(LockMotion()).at.y),
    );
  });

  test('racks have no rubber and keep their materials in dark', () {
    for (final build in [SmithMachine.model, FloorBar.model]) {
      Set<Stuff> stuffs(MachineModel model) => {
        for (final group in [...model.groups, ?model.inFront])
          for (final part in group.solids.parts) part.stuff,
      };

      expect(stuffs(build(PickerTones.dark)), stuffs(build()));
      for (final tones in [PickerTones.light, PickerTones.dark]) {
        expect(stuffs(build(tones)), isNot(contains(Parts.rubber(tones))));
      }
    }
  });
}
