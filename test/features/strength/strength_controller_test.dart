import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/muscle.dart';
import 'package:zenith/features/strength/strength_controller.dart';

void main() {
  test('filters by a muscle and clears it with a second tap', () {
    final controller = StrengthController(muscle: Muscle.back)
      ..toggleExercise('a')
      ..toggleMuscle(Muscle.back);
    expect((controller.muscle, controller.picked), (null, null));

    controller.toggleMuscle(Muscle.quads);
    expect(controller.muscle, Muscle.quads);
  });

  test('shows one exercise, only the average, or the figure', () {
    var told = 0;
    final controller = StrengthController()..addListener(() => told++);

    controller.toggleFigure();
    expect(controller.figure, isTrue);
    controller.toggleExercise('a');
    expect((controller.picked, controller.figure), ('a', false));
    controller.toggleOverall();
    expect((controller.picked, controller.overallOnly), (null, true));
    controller.toggleExercise('a');
    expect(controller.overallOnly, isFalse);
    controller.toggleExercise('a');
    expect(controller.picked, isNull);
    controller
      ..toggleExercise('b')
      ..close();
    expect(controller.picked, isNull);
    expect(told, 7);
  });
}
