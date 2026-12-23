import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/insights.dart';
import 'package:zenith/domain/muscle.dart';
import 'package:zenith/features/volume/volume_controller.dart';

void main() {
  test('a row filters and turns the figure to the muscle', () {
    final controller = VolumeController()..chooseRow(Muscle.back);

    expect(controller.muscle, Muscle.back);
    expect(controller.side, FigureSide.back);

    controller.chooseRow(Muscle.chest);
    expect(controller.side, FigureSide.front);
  });

  test('a second tap clears the filter and leaves the side', () {
    final controller = VolumeController()
      ..chooseRow(Muscle.glutes)
      ..chooseRow(Muscle.glutes);

    expect(controller.muscle, isNull);
    expect(controller.side, FigureSide.back);
  });

  test('shoulders and calves do not turn the figure', () {
    final controller = VolumeController()..turn();

    controller.chooseRow(Muscle.shoulders);
    controller.chooseRow(Muscle.calves);

    expect(controller.side, FigureSide.back);
  });

  test('a tap on the figure never turns it', () {
    final controller = VolumeController()..chooseOnFigure(Muscle.back);

    expect(controller.muscle, Muscle.back);
    expect(controller.side, FigureSide.front);
    controller.chooseOnFigure(Muscle.back);
    expect(controller.muscle, isNull);
  });

  test('opens on the side of a given muscle', () {
    expect(VolumeController(muscle: Muscle.hamstrings).side, FigureSide.back);
  });

  test('keeps week and unit and tells listeners', () {
    var told = 0;
    final controller = VolumeController(muscle: Muscle.core)
      ..addListener(() => told++)
      ..chooseBlock(3)
      ..chooseUnit(VolumeUnit.kg);

    expect((controller.block, controller.unit, told), (3, VolumeUnit.kg, 2));
    controller.showAll();
    expect(controller.muscle, isNull);
  });
}
