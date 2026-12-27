import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/theme/zenith_tokens.dart';
import 'package:zenith/domain/plan.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/features/running/row_mover.dart';
import 'package:zenith/features/running/running_controller.dart';
import 'package:zenith/features/running/window_motion.dart';
import 'package:zenith/ui/haptics.dart';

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
  testWidgets('with vibration switched off a moved row is silent', (
    tester,
  ) async {
    final felt = <Object?>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'HapticFeedback.vibrate') felt.add(call.arguments);
        return null;
      },
    );
    addTearDown(() => Haptics.on = true);
    Haptics.on = false;
    await tester.pumpWidget(const SizedBox());
    final (:mover, :controller, moving: _) = _mover(tester);

    mover
      ..lift(
        controller.workout!.exercises[3].id,
        rowTop: 300,
        rowSlot: 68,
        calm: true,
      )
      ..haul(-68)
      ..letGo();
    await tester.pump(Duration.zero);
    await tester.pump();

    expect(felt, isEmpty);
  });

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

  testWidgets('keeps the moved row lifted when finished ones go on top', (
    tester,
  ) async {
    await tester.pumpWidget(const SizedBox());
    final (:mover, :controller, moving: _) = _mover(tester);
    // Incline dumbbell is finished below the overhead press.
    final incline = controller.workout!.exercises[2].id;
    for (var i = 0; i < 3; i++) {
      await controller.session.logSet(
        incline,
        const SetEntry.strength(reps: 10, kg: 22),
      );
    }
    controller.session.skipRest();
    final lateral = controller.workout!.exercises[3].id;

    mover.lift(lateral, rowTop: 300, rowSlot: 68, calm: false);
    await tester.pumpAndSettle();
    mover
      ..haul(-136)
      ..letGo();
    await tester.pump(ZMotion.page);
    await tester.pump();

    final ids = [for (final e in controller.workout!.exercises) e.id];
    expect(mover.move!.from, ids.indexOf(lateral));
    await tester.pumpAndSettle();
  });
}
