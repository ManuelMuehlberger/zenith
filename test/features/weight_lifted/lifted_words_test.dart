import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/insights.dart';
import 'package:zenith/features/weight_lifted/lifted_words.dart';

import 'lifted_harness.dart';

void main() {
  test('the names below the wall fit with large text', () {
    for (final (width, scale) in [(366.0, 1.0), (296.0, 1.0), (296.0, 2.0)]) {
      final names = legendOf(
        liftedScene(Timeframe.days7, liftedMonths, width: width, scale: scale),
      );
      for (var i = 1; i < names.length; i++) {
        expect(names[i].place.left, greaterThan(names[i - 1].place.right));
      }
      expect(names.last.place.right, lessThanOrEqualTo(width - 15));
      expect(names.first.place.height, greaterThanOrEqualTo(44));
    }
  });
}
