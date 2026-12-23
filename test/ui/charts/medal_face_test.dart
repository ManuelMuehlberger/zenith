import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/theme/palettes.dart';
import 'package:zenith/ui/charts/medal_face.dart';

void main() {
  test('a disc is its colour under three layers of light', () {
    expect(
      (Canvas canvas) => paintDisc(
        canvas,
        const Rect.fromLTWH(0, 0, 40, 40),
        MedalPalette.record,
      ),
      paints
        ..circle(radius: 20, color: MedalPalette.record)
        ..circle(radius: 20)
        ..circle(radius: 20)
        ..circle(radius: 20),
    );
  });
}
