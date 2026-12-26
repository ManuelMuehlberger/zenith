import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/insights.dart';
import 'package:zenith/domain/strength_waves.dart';
import 'package:zenith/features/strength/wave_painter.dart';
import 'package:zenith/features/strength/wave_scene.dart';
import 'package:zenith/features/strength/waves_flight.dart';
import 'package:zenith/theme/palettes.dart';

import '../../helpers/redesign_checks.dart';
import 'strength_harness.dart';

void main() {
  testWidgets('goes from the waves of the card to those of the page', (
    tester,
  ) async {
    final list = [strength('a', percent: 40)];
    final model = WaveModel(
      all: list,
      span: WaveSpan(list, Timeframe.all, today),
      tones: WaveTones.light,
    );
    final card = WaveScene.ofCard([
      (
        id: 'a',
        color: WavePalette.text,
        points: [
          for (var k = 0; k <= waveSteps; k++) (const Offset(1, 20), 2.0),
        ],
      ),
    ]);
    final at = AnimationController(vsync: tester);
    addTearDown(at.dispose);
    await pumpZ(
      tester,
      WavesFlight(
        at: at,
        from: card,
        model: model,
        dates: const [],
        ends: null,
      ),
    );
    WavePainter painter() =>
        tester
                .widget<CustomPaint>(
                  find.descendant(
                    of: find.byType(WavesFlight),
                    matching: find.byType(CustomPaint),
                  ),
                )
                .painter!
            as WavePainter;

    expect(painter().scene.lines['a']!.points, card.lines['a']!.points);
    expect(painter().details, 0);

    at.value = 1;
    await tester.pump();
    expect(painter().scene.lines['a']!.points, model.scene.lines['a']!.points);
    expect(painter().details, 1);
  });
}
