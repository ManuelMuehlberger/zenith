import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/ui/training/pin_scene.dart';

void main() {
  test('the pin swings a little and hangs still again', () {
    final swing = Swing()..push();
    var most = 0.0;
    var steps = 0;
    while (swing.step()) {
      if (swing.angle.abs() > most) most = swing.angle.abs();
      expect(++steps, lessThan(400));
    }

    expect(most, inInclusiveRange(.03, .3));
    expect(swing.angle, 0);
  });
}
