import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/insights.dart';
import 'package:zenith/domain/strength_rings.dart';

void main() {
  test('without any training there is nothing to show', () {
    final rings = strengthRings(
      const StrengthReport(exercises: [], together: [], musclesWithData: {}),
      today: DateTime(2026, 12, 27),
      newBests: const [],
      gold: const [],
    );

    expect(rings.muscles, hasLength(10));
    expect(rings.muscles.any((muscle) => muscle.trained), isFalse);
    expect(rings.exercises, isEmpty);
    expect(rings.gainPercent(), isNull);
  });
}
