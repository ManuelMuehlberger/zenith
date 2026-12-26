import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/weight_way.dart';

void main() {
  test('the stored name reads back, anything unknown is "Last time"', () {
    for (final way in WeightWay.values) {
      expect(WeightWay.read(way.name), way);
    }
    expect(WeightWay.read(null), WeightWay.last);
    expect(WeightWay.read('ramp'), WeightWay.last);
    expect(WeightWay.values.map((way) => way.label), [
      'Last time',
      'Climbs',
      'Fixed',
    ]);
    expect(climbRange, 4);
  });
}
