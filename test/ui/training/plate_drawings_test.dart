import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/profile.dart';
import 'package:zenith/ui/training/plate_drawings.dart';

import '../../helpers/redesign_checks.dart';

PlatesShown _shown(
  List<double> load, {
  PlateColours colours = PlateColours.zenith,
  Set<int> fresh = const {},
  double drop = 1,
}) => PlatesShown(
  load: load,
  unit: WeightUnit.kg,
  colours: colours,
  fresh: fresh,
  drop: AlwaysStoppedAnimation(drop),
);

void main() {
  test('a new plate starts 30 away from its place', () {
    final plates = _shown([20, 10], fresh: {1}, drop: 0);

    expect(plates.away(0), 0);
    expect(plates.away(1), 30);
    expect(_shown([20], fresh: {0}).away(0), closeTo(0, 1e-9));
  });

  test('draws again only for other plates or colours', () {
    final drawing = SledDrawing(_shown([20, 10]));

    expect(drawing.shouldRepaint(SledDrawing(_shown([20, 10]))), isFalse);
    expect(drawing.shouldRepaint(SledDrawing(_shown([10, 20]))), isTrue);
    expect(
      SledDrawing(
        _shown([20]),
      ).shouldRepaint(SledDrawing(_shown([20], colours: PlateColours.iron))),
      isTrue,
    );
  });

  test('a touch is found in a drawing that is smaller', () {
    final drawing = SledDrawing(_shown([20]));
    const size = Size(250, 100);

    expect(drawing.scaleIn(size), lessThan(1));
    final middle = drawing.inside(size.center(Offset.zero), size);
    expect(middle.dx, closeTo(195, 1e-9));
    expect(middle.dy, closeTo(drawing.height / 2, 1e-9));
    expect(drawing.scaleIn(const Size(350, 160)), 1);
  });

  testWidgets('the sled takes many plates on a narrow screen', (tester) async {
    final many = [...List.filled(12, 25.0), 20.0, 10.0, 5.0, 2.5, 1.25];
    for (final drawing in [
      SledDrawing(_shown(many)),
      SledDrawing(_shown([])),
    ]) {
      await pumpZ(
        tester,
        CustomPaint(size: Size(280, drawing.height), painter: drawing),
        size: const Size(320, 640),
      );
      expect(tester.takeException(), isNull);
    }
  });
}
