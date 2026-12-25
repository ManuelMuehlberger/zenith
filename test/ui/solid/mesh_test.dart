import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/ui/solid/mesh.dart';

void main() {
  test('only a ring can cover itself', () {
    final turned = Mesh.turned(const [(.5, -.2, 0), (.5, .2, 0)], sides: 24);

    expect(turned.tangled, isFalse);
    expect(Mesh.block(1, 1, 1).tangled, isFalse);
    expect(Mesh.ring(.5, .1).tangled, isTrue);
  });
}
