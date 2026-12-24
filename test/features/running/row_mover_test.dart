import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/features/running/row_mover.dart';
import 'package:zenith/features/running/running_controller.dart';
import 'package:zenith/features/running/window_motion.dart';

List<String> _names(RunningController controller) => [
  for (final e in controller.workout!.exercises) e.exercise.name,
];

({RowMover mover, RunningController controller, List<bool> moving}) _mover(
  WidgetTester tester,
) {
  final controller = RunningController(
    stores: SampleStores(variant: SampleVariant.running),
    onError: (_) {},
  );
  final motion = WindowMotion(tester, position: 1, onSettled: () {});
  final moving = <bool>[];
  late final RowMover mover;
  mover = RowMover(
    vsync: tester,
    controller: controller,
    motion: motion,
    onChanged: () => moving.add(mover.move != null),
  )..height = 700;
  addTearDown(() {
    mover.dispose();
    motion.dispose();
    controller.dispose();
  });
  return (mover: mover, controller: controller, moving: moving);
}

void main() {
  testWidgets('a row that was let go is stored and laid down', (tester) async {
    await tester.pumpWidget(const SizedBox());
    final (:mover, :controller, :moving) = _mover(tester);
    final lateral = controller.workout!.exercises[3].id;

    mover
      ..lift(lateral, rowTop: 300, rowSlot: 68, calm: true)
      ..haul(-68)
      ..letGo();
    await tester.pump(Duration.zero);
    await tester.pump();

    expect(_names(controller)[2], 'Lateral raise');
    expect(mover.move, isNull);
    expect(moving.last, isFalse);
  });

  testWidgets('a step stays among the unfinished ones', (tester) async {
    await tester.pumpWidget(const SizedBox());
    final (:mover, :controller, moving: _) = _mover(tester);
    final before = _names(controller);

    mover.step(controller.workout!.exercises[1].id, -1);
    await tester.pump();
    expect(_names(controller), before);

    mover.step(controller.workout!.exercises[1].id, 1);
    await tester.pump();
    expect(_names(controller)[2], 'Overhead press');
  });
}
