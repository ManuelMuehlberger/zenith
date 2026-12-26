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

  test('finds a stored name, else follows the phone', () {
    expect(Appearance.named('dark'), Appearance.dark);
    expect(Appearance.named('sepia'), Appearance.automatic);
    expect(Appearance.named(null), Appearance.automatic);
  });
}
