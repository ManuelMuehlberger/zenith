import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/weight_step.dart';
import 'package:zenith/ui/training/step_motion.dart';

void main() {
  testWidgets('gives a value beside the grid a place of its own', (
    tester,
  ) async {
    final motion = StepMotion(
      vsync: tester,
      scale: (value: 21, grid: const StepGrid(2.5), min: 0, max: 30),
      extent: 48,
      flickLimit: 14,
      ownStop: true,
      onChanged: (_) {},
    );
    addTearDown(motion.dispose);

    expect(motion.neighbour(1), 22.5);
    expect(motion.neighbour(-1), 20);
    expect(motion.neighbour(-20), 0);
    expect(motion.neighbour(20), 30);
    expect(motion.valueAt(motion.position.value), 21);
    expect(motion.valueAt(motion.first), 0);
    expect(motion.valueAt(motion.last), 30);
  });

  testWidgets('keeps the lines where they are for a value between two', (
    tester,
  ) async {
    final motion = StepMotion(
      vsync: tester,
      scale: (value: 21, grid: const StepGrid(2.5), min: 0, max: 30),
      extent: 12,
      flickLimit: 60,
      onChanged: (_) {},
    );
    addTearDown(motion.dispose);

    expect(motion.position.value, 8.4);
    expect((motion.neighbour(1), motion.neighbour(-1)), (22.5, 20));
    expect(motion.neighbour(0), isNull);
  });

  testWidgets('stops at the multiples of the step', (tester) async {
    final values = <double>[];
    final motion = StepMotion(
      vsync: tester,
      scale: (value: 70.06, grid: const StepGrid(0.1), min: 20, max: 300),
      extent: 12,
      flickLimit: 60,
      onChanged: values.add,
    )..calm = true;
    addTearDown(motion.dispose);

    motion.move(2);

    expect(values, [70.2]);
    expect(motion.valueAt(motion.first), 20);
    expect(motion.valueAt(motion.last), 300);
  });

  testWidgets('follows a value and a step set from outside', (tester) async {
    final motion = StepMotion(
      vsync: tester,
      scale: (value: 10, grid: const StepGrid(1), min: 0, max: 50),
      extent: 48,
      flickLimit: 14,
      onChanged: (_) {},
    )..calm = true;
    addTearDown(motion.dispose);

    motion.update((value: 12, grid: const StepGrid(2), min: 0, max: 50));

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
      scale: (value: 10, grid: const StepGrid(1), min: 0, max: 50),
      extent: 12,
      flickLimit: 60,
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
