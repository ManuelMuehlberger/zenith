import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/ui/solid/light.dart';
import 'package:zenith/ui/solid/space.dart';

void main() {
  test('the sun shines from above', () {
    expect(Light.sun.y, greaterThan(0));
    expect(Light.sun.length, closeTo(1, 1e-9));
  });

  test('what faces the sun is brighter than what turns away', () {
    final stuff = Stuff(const Color(0xFF808080));
    int red(Vec facing) =>
        Light.colour(stuff, facing, const Vec(0, 0, 1)) >> 16 & 255;

    expect(red(Light.sun), greaterThan(red(Light.sun * -1)));
  });
}
