import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/insights.dart';
import 'package:zenith/domain/muscle.dart';
import 'package:zenith/features/strength/strength_controller.dart';

import 'strength_harness.dart';

StrengthReport _report(List<String> names) => StrengthReport(
  exercises: [for (final name in names) strength(name)],
  together: const [],
  musclesWithData: const {},
);

void main() {
  test('filters by a muscle and clears it with a second tap', () {
    final controller = StrengthController(muscle: Muscle.back);
    expect(controller.muscle, Muscle.back);

    controller.toggleMuscle(Muscle.back);
    expect(controller.muscle, isNull);
    controller.toggleMuscle(Muscle.quads);
    expect(controller.muscle, Muscle.quads);
    controller.showMuscle(null);
    expect(controller.muscle, isNull);
  });

  test('lets the first exercise stand out until one is chosen', () {
    final controller = StrengthController()..showSplit(true);
    final report = _report(['a', 'b']);

    expect(controller.split, isTrue);
    expect(controller.chosenOf(report)?.exercise.id, 'a');
    controller.choose('b');
    expect(controller.chosenOf(report)?.exercise.id, 'b');
    controller.showMuscle(Muscle.chest);
    expect(controller.chosenOf(report)?.exercise.id, 'a');
    expect(controller.chosenOf(_report([])), isNull);
  });
}
