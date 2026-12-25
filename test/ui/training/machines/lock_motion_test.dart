import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/ui/training/machines/lock_motion.dart';

/// Steps until it rests, and gives the number of pictures.
int _rest(LockMotion motion, {void Function()? seen}) {
  var pictures = 0;
  while (motion.step()) {
    seen?.call();
    expect(++pictures, lessThan(300));
  }
  return pictures;
}

void main() {
  test('it rests in the lock from the start', () {
    final motion = LockMotion();

    expect(motion.part(0, 1), 1);
    expect(motion.give, 0);
    expect(motion.step(), isFalse);
  });

  test('the catch closes before the weight comes down on it', () {
    final motion = LockMotion()..open();
    expect((motion.part(.1, .5), motion.part(.5, .85)), (0, 0));

    final ways = <(double, double)>[];
    final pictures = _rest(
      motion,
      seen: () => ways.add((motion.part(.1, .5), motion.part(.5, .85))),
    );

    // About a second.
    expect(pictures, inInclusiveRange(45, 75));
    for (final (closed, down) in ways) {
      if (down > 0) expect(closed, 1);
    }
    expect(motion.part(.5, .85), 1);
  });

  test('it gives way to a plate and comes back', () {
    final motion = LockMotion()..push();
    var most = 0.0;
    _rest(motion, seen: () => most = most > motion.give ? most : motion.give);
    expect(most, inExclusiveRange(.02, .2));
    expect(motion.give, 0);

    motion
      ..push(off: true)
      ..step();
    expect(motion.give, lessThan(0));
    motion.rest();
    expect(motion.give, 0);
  });
}
