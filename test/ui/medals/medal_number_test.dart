import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/ui/medals/medal_number.dart';

import '../../helpers/medals.dart';
import '../../helpers/redesign_checks.dart';

void main() {
  forgetMedalsAfterEach();

  test('the field is bright inside and dark outside', () {
    const side = medalFieldSide;
    final shape = Uint8List(side * side * 4);
    for (var y = 100; y < 400; y++) {
      for (var x = 100; x < 400; x++) {
        shape[(y * side + x) * 4] = 255;
      }
    }

    final field = distanceField(shape);
    int at(int x, int y) => field[(y * side + x) * 4];

    expect(at(250, 250), 255);
    expect(at(10, 10), 0);
    expect(at(100, 250), closeTo(128, 3));
    expect(at(130, 250), greaterThan(at(105, 250)));
    expect(field[3], 255);
  });

  testWidgets('a number stands upright in the middle', (tester) async {
    await tester.runAsync(loadZenithFonts);
    final (width, pixels) = (await tester.runAsync(() async {
      final image = await medalNumberField('7');
      final data = await image.toByteData();
      return (image.width, data!.buffer.asUint8List());
    }))!;
    bool inside(int x, int y) => pixels[(y * width + x) * 4] > 127;
    int inked(int row) =>
        [for (var x = 0; x < width; x++) x].where((x) => inside(x, row)).length;
    final rows = [
      for (var y = 0; y < width; y++)
        if (inked(y) > 0) y,
    ];

    // A 7 has its bar on top.
    expect(inked(rows.first + 10), greaterThan(inked(rows.last - 10)));
    expect((rows.first + rows.last) / 2, closeTo(width / 2, 12));
  });
}
