import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/ui/training/plate_drawings.dart';

class _Drawing extends PickerDrawing {
  _Drawing() : super(200);

  @override
  void draw(Canvas canvas, double end) {}

  @override
  bool shouldRepaint(_Drawing old) => false;
}

void main() {
  test('a touch is found in a drawing that is smaller', () {
    final drawing = _Drawing();
    const size = Size(250, 100);

    expect(drawing.scaleIn(size), lessThan(1));
    final middle = drawing.inside(size.center(Offset.zero), size);
    expect(middle.dx, closeTo(195, 1e-9));
    expect(middle.dy, closeTo(100, 1e-9));
    expect(drawing.scaleIn(const Size(350, 200)), 1);
  });
}
