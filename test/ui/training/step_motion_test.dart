import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/ui/training/step_motion.dart';

void main() {
  testWidgets('counts uneven values from where they are', (tester) async {
    final motion = StepMotion(
      vsync: tester,
      scale: (value: 21, step: 2.5, min: 0, max: 30),
      extent: 48,
      flickLimit: 14,
      onChanged: (_) {},
    );
    addTearDown(motion.dispose);

    expect(motion.neighbour(1), 23.5);
    expect(motion.neighbour(-20), 0);
    expect(motion.neighbour(20), 30);
    expect(motion.valueAt(motion.first), 0);
    expect(motion.valueAt(motion.last), 30);
  });

  testWidgets('keeps a fixed grid on the multiples of the step', (
    tester,
  ) async {
    final values = <double>[];
    final motion = StepMotion(
      vsync: tester,
      scale: (value: 70.06, step: 0.1, min: 20, max: 300),
      extent: 12,
      flickLimit: 60,
      fixedGrid: true,
      onChanged: values.add,
    )..calm = true;
    addTearDown(motion.dispose);

    motion.move(2);

    expect(values, [70.3]);
    expect(motion.valueAt(motion.first), 20);
    expect(motion.valueAt(motion.last), 300);
  });

  testWidgets('follows a value and a step set from outside', (tester) async {
    final motion = StepMotion(
      vsync: tester,
      scale: (value: 10, step: 1, min: 0, max: 50),
      extent: 48,
      flickLimit: 14,
      onChanged: (_) {},
    )..calm = true;
    addTearDown(motion.dispose);

    motion.update((value: 12, step: 2, min: 0, max: 50));

    expect(motion.position.value, 6);
    expect(motion.neighbour(1), 14);
  });

  testWidgets('a move says what passes, and null where it stops', (
    tester,
  ) async {
    final reported = <double>[];
    final rolling = <double?>[];
    final motion = StepMotion(
      vsync: tester,
      scale: (value: 10, step: 1, min: 0, max: 50),
      extent: 12,
      flickLimit: 60,
      fixedGrid: true,
      onChanged: reported.add,
      onRolling: rolling.add,
    );
    addTearDown(motion.dispose);

    motion.move(5);
    expect(reported, [15]);
    expect(rolling, [10]);
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 20));
    }

    expect(rolling, containsAllInOrder([10, 13, 15, null]));
    expect(rolling.last, isNull);
  });
}
