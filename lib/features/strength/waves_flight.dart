import 'package:material_ui/material_ui.dart';

import 'wave_painter.dart';
import 'wave_scene.dart';

/// The waves on the way between the card on Insights and the page. They are
/// drawn beyond their own box, up to the top of the card.
class WavesFlight extends StatelessWidget {
  const WavesFlight({
    required this.at,
    required this.from,
    required this.model,
    required this.dates,
    required this.ends,
    super.key,
  });

  /// 0 on the card, 1 on the page.
  final Animation<double> at;
  final WaveScene from;
  final WaveModel model;
  final List<WaveDate> dates;
  final WaveEnds? ends;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: at,
    builder: (context, _) => CustomPaint(
      size: const Size(double.infinity, WaveLayout.graphHeight),
      painter: WavePainter(
        scene: WaveScene.lerp(from, model.scene, at.value),
        tones: model.tones,
        now: 1,
        details: (at.value * 5 - 4).clamp(0.0, 1.0),
        dates: dates,
        ends: ends,
        solo: model.picked != null,
        scaler: MediaQuery.textScalerOf(context),
      ),
    ),
  );
}
