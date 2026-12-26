import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/theme/palettes.dart';
import 'package:zenith/ui/solid/space.dart';
import 'package:zenith/ui/training/machines/lock_motion.dart';
import 'package:zenith/ui/training/machines/machine_kit.dart';
import 'package:zenith/ui/training/machines/sled_machines.dart';
import 'package:zenith/ui/training/solid_plates.dart';

void main() {
  for (final (name, model) in [
    ('leg press', LegPress.model()),
    ('hack squat', HackSquat.model()),
  ]) {
    final [frame, sled, ...catches] = model.groups;

    test('$name: the sled comes down on its lock, the frame stays', () {
      final motion = LockMotion()..open();
      final up = sled.pose(motion).at;
      final stands = frame.pose(motion);
      motion.rest();

      expect(up.y, greaterThan(sled.pose(motion).at.y + .15));
      expect(frame.pose(motion).same(stands), isTrue);
    });

    test('$name: the wheels are not covered by the sled they are on', () {
      final wheels = sled.solids.parts.where(
        (part) => part.stuff == Parts.rubber(PickerTones.light),
      );
      expect(wheels, hasLength(8));
      expect(wheels.every((wheel) => wheel.nearer > 0), isTrue);
    });

    test('$name: there is a lock on each side, and both turn', () {
      expect(catches, hasLength(2));
      for (final one in catches) {
        final motion = LockMotion()..open();
        final open = one.pose(motion);
        motion.rest();
        final closed = one.pose(motion);
        expect(
          (open.direction(const Vec(0, 1, 0)) -
                  closed.direction(const Vec(0, 1, 0)))
              .length,
          greaterThan(.4),
        );
      }
    });

    test('$name: the plates of both sides go with the sled', () {
      final motion = LockMotion();
      final far = model.farPeg!;
      Vec between(Peg peg) => peg.pose(motion).at - sled.pose(motion).at;
      final near = between(model.peg).length;

      expect(between(far).length, closeTo(near, 1e-9));
      motion.open();
      expect(between(model.peg).length, closeTo(near, 1e-9));
      // They point away from each other.
      const out = Vec(0, 0, 1);
      expect(
        model.peg
            .pose(motion)
            .direction(out)
            .dot(far.pose(motion).direction(out)),
        closeTo(-1, 1e-9),
      );
    });
  }
}
