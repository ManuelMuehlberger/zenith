import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/theme/palettes.dart';
import 'package:zenith/ui/card_art/sea.dart';

import 'card_harness.dart';

void main() {
  test('three waves reach down to the edge of the card', () {
    final waves = [
      for (final call in callsOf((card) => paintSea(card, 110), #drawPath))
        if ((call.positionalArguments[1] as Paint).style == PaintingStyle.fill)
          (
            (call.positionalArguments[1] as Paint).color.toARGB32(),
            (call.positionalArguments[0] as Path).getBounds(),
          ),
    ];
    expect(
      [for (final (color, _) in waves) color],
      [for (final color in CardTones.light.looks.first.sea) color.toARGB32()],
    );
    for (final (_, area) in waves) {
      expect(area.bottom, greaterThan(cardSize.height));
      expect(area.left, lessThan(0));
      expect(area.right, greaterThan(cardSize.width));
    }
  });

  test('the light is around the cover', () {
    const center = Offset(161, 90);
    final rings = [
      for (final call in callsOf(
        (card) => paintGlow(card, center, 50),
        #drawPath,
      ))
        (call.positionalArguments[0] as Path).getBounds(),
    ];
    expect(rings, hasLength(2));
    expect(rings.first.center, center);
    expect(rings.first.width, 2 * (50 + glowReach));
    expect(rings.last.width, greaterThan(100));
  });
}
