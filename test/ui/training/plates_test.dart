import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/profile.dart';
import 'package:zenith/theme/palettes.dart';
import 'package:zenith/ui/training/plates.dart';

const lbInKg = 0.45359237;

void main() {
  List<double> side(double kg, {List<double> off = const []}) =>
      plateLoad(kg, WeightUnit.kg, off: off);

  test('all sizes: the fewest plates, and the nearest lower weight', () {
    expect(side(20), isEmpty);
    expect(side(21), isEmpty);
    expect(side(22.5), [1.25]);
    expect(side(62.5), [20, 1.25]);
    // As few as 20 and 20, and the heavier plate goes first.
    expect(side(100), [25, 15]);
    expect(side(90), [25, 10]);
    expect(side(50), [15]);
    expect(side(137.5), [25, 25, 5, 2.5, 1.25]);
    expect(side(260), [25, 25, 25, 25, 20]);
  });

  test('few sizes: the exact combination, also past the largest plate', () {
    // Only 20 and 15 are on.
    expect(fewestPlates(35, [20, 15]), [20, 15]);
    // 20 first would leave 10, which nothing makes.
    expect(fewestPlates(30, [20, 15]), [15, 15]);
    expect(fewestPlates(34, [20, 15]), [15, 15]);
    expect(side(70, off: [25, 10, 2.5, 1.25]), [20, 5]);
    expect(side(80, off: [25, 5, 2.5, 1.25]), [20, 10]);
  });

  test('only one size, and none', () {
    const onlyTwenty = [25.0, 15.0, 10.0, 5.0, 2.5, 1.25];
    expect(side(100, off: onlyTwenty), [20, 20]);
    expect(side(119, off: onlyTwenty), [20, 20]);
    expect(side(59, off: onlyTwenty), isEmpty);
    expect(side(100, off: plateSizes(WeightUnit.kg)), isEmpty);
    expect(fewestPlates(40, []), isEmpty);
  });

  test('pounds have their own bar and sizes', () {
    List<double> pounds(double lb, {List<double> off = const []}) =>
        plateLoad(lb * lbInKg, WeightUnit.lb, off: off);

    expect(pounds(45), isEmpty);
    expect(pounds(135), [45]);
    expect(pounds(165), [35, 25]);
    expect(pounds(135, off: [45]), [35, 10]);
    // 61.2 kg is 134.92 lb and is written as 135.
    expect(plateLoad(61.2, WeightUnit.lb), [45]);
  });

  test('below the empty bar nothing is on it', () {
    expect(side(10), isEmpty);
    expect(side(0), isEmpty);
    expect(PlateRig.bar.total(side(10), WeightUnit.kg), 20);
  });

  test('a machine counts both sides, or one', () {
    expect(plateLoad(140, WeightUnit.kg, rig: PlateRig.machine), [25, 25, 20]);
    expect(PlateRig.machine.total([25, 25, 20], WeightUnit.kg), 140);
    expect(plateLoad(35, WeightUnit.kg, rig: PlateRig.oneSide), [25, 10]);
    expect(PlateRig.oneSide.total([25, 10], WeightUnit.kg), 35);
  });

  test('a bar with one end on the floor takes plates on the other', () {
    expect(plateLoad(65, WeightUnit.kg, rig: PlateRig.oneEnd), [25, 20]);
    expect(PlateRig.oneEnd.total([25, 20], WeightUnit.kg), 65);
    expect(PlateRig.oneEnd.base(WeightUnit.lb), 45);
  });

  test('a belt takes single plates', () {
    expect(plateLoad(12.5, WeightUnit.kg, rig: PlateRig.belt), [10, 2.5]);
    expect(PlateRig.belt.total([10, 2.5], WeightUnit.kg), 12.5);
    expect(PlateRig.bar.base(WeightUnit.lb), 45);
  });

  test('tapped plates stay while they weigh what is shown', () {
    List<double> kept(double kg, List<double> plates, {List<double>? off}) =>
        plateLoad(kg, WeightUnit.kg, kept: plates, off: off ?? const []);

    expect(kept(70, [5, 20]), [5, 20]);
    expect(kept(80, [10, 10, 10]), [10, 10, 10]);
    expect(kept(100, [5, 20]), [25, 15]);
    expect(kept(70, [5, 20], off: [5]), [25]);
  });

  test('each size has its colour in every set', () {
    expect(
      plateLook(PlateColours.zenith, 25, WeightUnit.kg),
      PlatePalette.zenith.first,
    );
    expect(
      plateLook(PlateColours.competition, 1.25, WeightUnit.kg),
      PlatePalette.competition.last,
    );
    expect(
      plateLook(PlateColours.iron, 35, WeightUnit.lb),
      PlatePalette.iron[1],
    );
  });

  test('the small Zenith plates are greys, lighter for the lighter plate', () {
    expect(
      [
        for (final size in [5.0, 2.5, 1.25])
          plateLook(PlateColours.zenith, size, WeightUnit.kg),
      ],
      const [
        (Color(0xFF5B615E), Color(0xFFFFFFFF)),
        (Color(0xFFA9AEAB), Color(0xFF141515)),
        (Color(0xFFF6F7F5), Color(0xFF141515)),
      ],
    );
  });

  test('15 kg has its own colour, and pounds keep theirs', () {
    expect(plateLook(PlateColours.zenith, 15, WeightUnit.kg), (
      const Color(0xFFB92F0E),
      const Color(0xFFFFFFFF),
    ));
    expect(plateLook(PlateColours.competition, 15, WeightUnit.kg), (
      const Color(0xFFF2C230),
      const Color(0xFF141515),
    ));
    // Pounds have the looks of the kg sizes without the one of 15.
    expect(
      [
        for (final size in plateSizes(WeightUnit.lb))
          plateLook(PlateColours.competition, size, WeightUnit.lb).$1,
      ],
      const [
        Color(0xFFC8202B),
        Color(0xFF1D58B4),
        Color(0xFF2B8A4B),
        Color(0xFFF6F7F5),
        Color(0xFF1E2020),
        Color(0xFFA9AEAB),
      ],
    );
    expect(
      [
        for (final size in plateSizes(WeightUnit.lb))
          plateKind(size, WeightUnit.lb),
      ],
      [0, 1, 3, 4, 5, 6],
    );
  });

  test('only a bar weighs something without plates', () {
    expect(PlateRig.bar.base(WeightUnit.kg), 20);
    expect(PlateRig.bar.base(WeightUnit.lb), 45);
    expect(PlateRig.machine.base(WeightUnit.kg), 0);
  });
}
