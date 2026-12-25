import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/ui/training/solid_motion.dart';

void main() {
  testWidgets('goes sixty steps a second and stops by itself', (tester) async {
    var steps = 0;
    var pictures = 0;
    final motion = SolidMotion(tester, () => ++steps < 30)
      ..addListener(() => pictures++);

    motion.start();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 34));
    expect(steps, 2);
    // A hiccup does not make it jump.
    await tester.pump(const Duration(seconds: 1));
    expect(steps, 6);
    await tester.pumpAndSettle(const Duration(milliseconds: 17));
    expect(steps, 30);
    expect(tester.hasRunningAnimations, isFalse);
    expect(pictures, greaterThan(5));
    motion.dispose();
  });

  test('a finger passes places, and a flick goes on', () {
    final drag = PlaceDrag(50)..start();

    expect([drag.move(30), drag.move(30), drag.move(-70)], [0, 1, -1]);
    drag.start();
    expect(drag.flick(0), 0);
    expect(drag.flick(1000), 4);
    expect(drag.flick(-100000), -12);
  });
}
