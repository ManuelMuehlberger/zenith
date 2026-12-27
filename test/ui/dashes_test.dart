import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/theme/zenith_tokens.dart';
import 'package:zenith/ui/dashes.dart';

void main() {
  test('dashes go all the way round, inside the card', () {
    final color = ZColors.light.dashed;

    expect(
      (Canvas canvas) => ZDashes(color).paint(canvas, const Size(100, 60)),
      paints
        ..path(color: color, strokeWidth: 2, style: PaintingStyle.stroke)
        ..path(color: color, strokeWidth: 2, style: PaintingStyle.stroke),
    );
  });

  test('whole, it is one line inside the card', () {
    final color = ZColors.light.accent;
    expect(
      (Canvas canvas) =>
          ZDashes(color, whole: true).paint(canvas, const Size(100, 60)),
      paints..rrect(color: color, strokeWidth: 3, style: PaintingStyle.stroke),
    );
  });

  test('is only painted again in another look', () {
    final one = ZDashes(ZColors.light.dashed);

    expect(one.shouldRepaint(ZDashes(ZColors.light.dashed)), isFalse);
    expect(one.shouldRepaint(ZDashes(ZColors.light.ink)), isTrue);
    final whole = ZDashes(ZColors.light.dashed, whole: true);
    expect(one.shouldRepaint(whole), isTrue);
  });
}
