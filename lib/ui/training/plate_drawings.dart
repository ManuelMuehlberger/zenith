import 'dart:math';

import 'package:material_ui/material_ui.dart';

/// The width the drawings of the pickers are made for. It reaches 20 beyond
/// both sides of the picker, over the padding of a sheet.
const _width = 390.0;

/// A drawing made [_width] wide and [height] high, centred, and made smaller
/// where there is less room.
// policy: allow-public-api shared by the drawings of the pickers
abstract class PickerDrawing extends CustomPainter {
  const PickerDrawing(this.height, {super.repaint});
  final double height;

  /// How much smaller it is drawn in [size].
  double scaleIn(Size size) =>
      min(1, min((size.width + 40) / _width, size.height / height));

  Offset _start(Size size, double scale) => Offset(
    (size.width - _width * scale) / 2,
    (size.height - height * scale) / 2,
  );

  /// Where [at] in the widget lies in the drawing.
  Offset inside(Offset at, Size size) {
    final scale = scaleIn(size);
    return (at - _start(size, scale)) / scale;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final scale = scaleIn(size);
    final start = _start(size, scale);
    canvas
      ..save()
      ..translate(start.dx, start.dy)
      ..scale(scale);
    draw(canvas, (size.width + 20 - start.dx) / scale);
    canvas.restore();
  }

  /// [end] is the right edge of the sheet.
  void draw(Canvas canvas, double end);
}
