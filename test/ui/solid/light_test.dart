import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/ui/solid/light.dart';

void main() {
  test('the sun shines from above', () {
    expect(Light.sun.y, greaterThan(0));
    expect(Light.sun.length, closeTo(1, 1e-9));
  });
}
