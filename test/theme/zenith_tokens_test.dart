import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/theme/zenith_tokens.dart';

void main() {
  test('steel runs at 160 degrees on wide and on square cards', () {
    const steel = ZColors.light;
    for (final size in const [Size(358, 90), Size(170, 170)]) {
      final bounds = Offset.zero & size;
      final turn = steel.steel.transform!.transform(bounds)!;
      final direction =
          MatrixUtils.transformPoint(turn, bounds.bottomCenter) -
          MatrixUtils.transformPoint(turn, bounds.topCenter);
      // CSS counts from the top, clockwise. 160 degrees points down and a
      // little to the right.
      expect(direction.direction * 180 / 3.14159265 + 90, closeTo(160, 0.01));
    }
  });
}
