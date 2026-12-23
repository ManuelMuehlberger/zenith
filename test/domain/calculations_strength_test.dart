import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/calculations_strength.dart';
import 'package:zenith/domain/cover.dart';
import 'package:zenith/domain/history.dart';
import 'package:zenith/domain/insights.dart';
import 'package:zenith/domain/plan.dart';

void main() {
  final today = DateTime(2026, 12, 22);
  const frame = Timeframe.days7;

  test('strength is not calculated yet', () {
    final workout = PastWorkout(
      id: 'w',
      name: 'Push day',
      style: CoverStyle.mosaic,
      color: CoverColor.orange,
      startedAt: today,
      minutes: 1,
      exercises: const [],
    );

    for (final calculation in <Object? Function()>[
      () => oneRepMax(const SetEntry()),
      () => strengthReport([], today: today, frame: frame),
      () => exerciseReport([], 'bench', today: today, frame: frame),
      () => workoutSummary([], workout),
      () => achievementReport([], today: today, weeklyGoal: 3),
    ]) {
      expect(calculation, throwsUnimplementedError);
    }
  });
}
