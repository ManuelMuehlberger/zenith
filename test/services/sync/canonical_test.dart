import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/services/sync/canonical.dart';

void main() {
  test('equal values are equal texts', () {
    expect(canonical({'b': 60.0, 'a': 1}), '{"a":1,"b":60}');
    expect(canonical({'a': 1, 'b': 60}), canonical({'b': 60.0, 'a': 1.0}));
    expect(canonical([2.5, null, true, 'ü']), '[2.5,null,true,"ü"]');
    expect(canonical(-0.0), '0');
    expect(
      canonical({
        'x': <String, Object?>{'b': 1, 'a': 2},
      }),
      '{"x":{"a":2,"b":1}}',
    );
  });

  test('what JSON cannot hold is refused', () {
    for (final value in [double.nan, double.infinity, DateTime(2026)]) {
      expect(() => canonical(value), throwsFormatException);
    }
  });
}
