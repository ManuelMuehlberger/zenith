import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/appearance.dart';

void main() {
  test('the stored names stay', () {
    expect(
      [for (final appearance in Appearance.values) appearance.name],
      ['automatic', 'light', 'dark'],
    );
  });

  test('says in a list what automatic means', () {
    expect(Appearance.automatic.label, 'Automatic');
    expect(Appearance.automatic.choice, 'Same as the phone');
  });
}
