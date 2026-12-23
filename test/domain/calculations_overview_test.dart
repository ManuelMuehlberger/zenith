import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/calculations_overview.dart';
import 'package:zenith/domain/insights.dart';

void main() {
  final today = DateTime(2026, 12, 22);
  const frame = Timeframe.days7;

  test('the overview is not calculated yet', () {
    for (final calculation in <Object? Function()>[
      () => workoutTimeReport([], today: today),
      () => bodyWeightReport([], today: today, frame: frame),
      () => workoutSuggestions([], [], today: today),
    ]) {
      expect(calculation, throwsUnimplementedError);
    }
  });
}
