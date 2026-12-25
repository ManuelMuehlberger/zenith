import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/insights.dart';
import 'package:zenith/features/insights/strength_card_waves.dart';
import 'package:zenith/theme/palettes.dart';

import '../../helpers/redesign_checks.dart';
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

  testWidgets('works the waves out once for the same exercises and day', (
    tester,
  ) async {
    final list = [strength('a')];
    CardWaves painted() => tester
        .widgetList<CustomPaint>(find.byType(CustomPaint))
        .map((paint) => paint.painter)
        .whereType<StrengthCardPainter>()
        .single
        .picture;
    Future<void> pump(List<ExerciseStrength> exercises, DateTime day) =>
        pumpZ(tester, CardWavesPicture(exercises, day));

    await pump(list, today);
    final first = painted();
    await pump(list, today.add(const Duration(minutes: 1)));
    expect(painted(), same(first));
    expect(
      find.descendant(
        of: find.byType(CardWavesPicture),
        matching: find.byType(RepaintBoundary),
      ),
      findsOneWidget,
    );
    await pump([...list], today);
    expect(painted(), isNot(same(first)));
  });
}
