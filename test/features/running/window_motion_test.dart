import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/features/running/window_motion.dart';
import 'package:zenith/theme/zenith_tokens.dart';

({WindowMotion motion, List<int> settled}) _motion(WidgetTester tester) {
  final settled = <int>[];
  late final WindowMotion motion;
  motion = WindowMotion(
    tester,
    position: 1,
    onSettled: () => settled.add(motion.aim),
  );
  addTearDown(motion.dispose);
  return (motion: motion, settled: settled);
}

void main() {
  testWidgets('folds into a list in its own time', (tester) async {
    await tester.pumpWidget(const SizedBox());
    final (:motion, settled: _) = _motion(tester);

    expect(motion.fold.duration, ZMotion.fold);
  });

  testWidgets('glides a bit beyond and settles once', (tester) async {
    await tester.pumpWidget(const SizedBox());
    final (:motion, :settled) = _motion(tester);
    var furthest = 0.0;
    motion.position.addListener(() {
      if (motion.position.value > furthest) furthest = motion.position.value;
    });

    motion.glideTo(3);
    expect(settled, isEmpty);
    await tester.pumpAndSettle();

    expect(furthest, greaterThan(3));
    expect(motion.position.value, 3);
    expect(settled, [3]);
  });

  testWidgets('with less motion it is there at once', (tester) async {
    await tester.pumpWidget(const SizedBox());
    final (:motion, :settled) = _motion(tester);
    motion
      ..calm = true
      ..glideTo(2)
      ..grow(height: 100, top: 10);

    expect((motion.position.value, motion.heightShift), (2, 0));
    expect(settled, [2]);
  });

  testWidgets('a changed height runs out', (tester) async {
    await tester.pumpWidget(const SizedBox());
    final (:motion, settled: _) = _motion(tester);

    motion.grow(height: 100, top: 10);
    expect((motion.heightShift, motion.topShift), (-100, -10));
    await tester.pumpAndSettle();

    expect((motion.heightShift, motion.topShift), (0, 0));
  });

  testWidgets('a finger that barely moved drags nothing', (tester) async {
    await tester.pumpWidget(const SizedBox());
    final (:motion, settled: _) = _motion(tester);

    motion
      ..touch(100, Duration.zero, first: 1, last: 3)
      ..move(98, const Duration(milliseconds: 16));

    expect((motion.dragging, motion.position.value), (false, 1));
  });
}
