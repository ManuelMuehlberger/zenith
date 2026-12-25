import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/ui/solid/space.dart';
import 'package:zenith/ui/training/machines/arm_machines.dart';
import 'package:zenith/ui/training/machines/lock_motion.dart';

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
}
