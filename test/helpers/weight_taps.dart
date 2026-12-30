import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/profile.dart';

/// One tap in each weight picker: the weight before and after it, as shown.
class WeightTap {
  const WeightTap(this.exercise, this.unit, this.from, this.to, [this.button]);
  final String exercise;
  final WeightUnit unit;
  final double from;
  final double to;

  /// What is tapped. The dumbbell is rolled one size up instead.
  final String? button;

  Future<void> make(WidgetTester tester) async {
    if (button case final label?) {
      await tester.tap(find.bySemanticsLabel(label).first);
    } else {
      final handle = tester.ensureSemantics();
      tester.semantics.increase(find.semantics.byLabel('Dumbbell'));
      handle.dispose();
    }
    await tester.pumpAndSettle();
  }
}

const weightTaps = [
  WeightTap('Overhead press', WeightUnit.lb, 80, 170, 'Add two 45 lb plates'),
  WeightTap('Calf raise', WeightUnit.lb, 80, 85, '+ 5'),
  WeightTap('Leg press', WeightUnit.lb, 90, 180, 'Add two 45 lb plates'),
  WeightTap('Incline dumbbell', WeightUnit.lb, 40, 45),
  WeightTap('Pull-up', WeightUnit.lb, 10, 55, 'Add a 45 lb plate'),
  WeightTap('Overhead press', WeightUnit.kg, 40, 50, 'Add two 5 kg plates'),
  WeightTap('Calf raise', WeightUnit.kg, 40, 42.5, '+ 2.5'),
  WeightTap('Leg press', WeightUnit.kg, 40, 50, 'Add two 5 kg plates'),
  WeightTap('Incline dumbbell', WeightUnit.kg, 20, 22),
  WeightTap('Pull-up', WeightUnit.kg, 10, 15, 'Add a 5 kg plate'),
];
