import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/features/insights/strength_card_waves.dart';
import 'package:zenith/theme/palettes.dart';

import '../strength/strength_harness.dart';

void main() {
  test('draws the twelve most done, thicker the more they gained', () {
    final list = [
      for (var i = 0; i < 14; i++)
        strength('e$i', percent: i * 10.0, ago: const [60, 30, 2]),
    ];

    final waves = CardWaves(list, today).waves;

    expect(waves, hasLength(CardWaves.count));
    final widths = [for (final wave in waves) wave.points.last.$2];
    expect(widths.first, greaterThan(widths.last));
    expect(waves.map((w) => w.color), contains(WavePalette.ranked.first));
    expect(waves.first.points.first.$1.dx, -2);
  });

  test('stays thin before anything was repeated', () {
    final waves = CardWaves([
      strength('a', percent: null, ago: const [0]),
    ], today).waves;

    expect({for (final (_, width) in waves.single.points) width}, {1.6});
    expect(CardWaves(const [], today).waves, isEmpty);
  });

  test('paints again only for other exercises or another day', () {
    final list = [strength('a')];
    final painter = StrengthCardPainter(list, today);

    expect(painter.shouldRepaint(StrengthCardPainter(list, today)), isFalse);
    expect(
      painter.shouldRepaint(StrengthCardPainter([...list], today)),
      isTrue,
    );
  });
}
