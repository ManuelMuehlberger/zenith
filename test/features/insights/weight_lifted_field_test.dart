import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/features/insights/weight_lifted_field.dart';

const _block = (left: 100.0, top: 60.0, right: 200.0, bottom: 120.0);

void main() {
  test('the field is full under the letters and empty far away', () {
    final field = LetterField([_block], 366, 180);
    expect(field.at(150, 90), greaterThan(0.8));
    expect(field.at(340, 20), 0);
    expect(field.at(-500, -500), 0);
  });

  test('the ripples give way only near the letters', () {
    final field = LetterField([_block], 366, 180);
    final (x, y) = field.moved(208, 90);
    expect(x, greaterThan(210));
    expect(y, closeTo(90, 1));
    expect(field.moved(340, 20), (340, 20));
  });

  test('a ring that cannot be seen has no line', () {
    final field = LetterField(const [], 366, 180);
    expect(ringLoop(field, (x: 500, y: 90, radius: 40), 40), isNull);
    final loop = ringLoop(field, (x: 100, y: 90, radius: 40), 40)!;
    expect(loop[0], closeTo(140, 0.001));
    expect(loop[1], closeTo(90, 0.001));
  });

  test('rings come in pairs, half a pitch apart', () {
    expect(ringRadii(20), [20, 14.5, 9, 3.5]);
  });

  test('a heavier part has a larger drop, one part stands right', () {
    final two = liftedDrops([1000, 8000], width: 366, height: 180);
    expect(two.first.radius, closeTo(two.last.radius / 2, 0.001));
    expect(two.map((d) => d.x), [40, 326]);
    final one = liftedDrops([500], width: 366, height: 180, top: 20).single;
    expect(one.radius, 230);
    expect(one.x, closeTo(248.88, 0.01));
    expect(one.y, closeTo(131.6, 0.01));
    expect(liftedDrops(const [], width: 366, height: 180), isEmpty);
  });
}
