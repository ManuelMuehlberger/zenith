import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../theme/palettes.dart';
import '../../theme/zenith_tokens.dart';

/// The next medal, not reached yet: a ring of [stripes], filled up to
/// [progress] of 1.
// policy: allow-public-api redesign contract
class OpenMedal extends StatelessWidget {
  const OpenMedal({
    required this.value,
    required this.unit,
    required this.progress,
    required this.stripes,
    required this.size,
    this.label,
    super.key,
  });
  final String value;
  final String unit;
  final double progress;
  final int stripes;
  final double size;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final ring = CustomPaint(
      painter: _RingPainter(
        progress: progress,
        stripes: stripes,
        tones: context.art.medals,
      ),
      child: SizedBox.square(
        dimension: size,
        child: Padding(
          padding: EdgeInsets.all(size * .14),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            // The words are part of the drawing.
            child: MediaQuery.withNoTextScaling(child: _words(context)),
          ),
        ),
      ),
    );
    final label = this.label;
    if (label == null) return ExcludeSemantics(child: ring);
    return Semantics(
      container: true,
      label: label,
      excludeSemantics: true,
      child: ring,
    );
  }

  Widget _words(BuildContext context) {
    final ink = context.z.inkSoft;
    final large = size >= 90;
    return Column(
      spacing: 3,
      children: [
        Text(
          value,
          style: ZText.number.copyWith(
            fontSize: !large ? 17 : (value.length < 4 ? 28 : 20),
            color: ink,
          ),
        ),
        if (large && unit.isNotEmpty)
          Text(
            unit,
            style: ZText.tiny.copyWith(
              fontSize: 13,
              fontVariations: const [FontVariation('wght', 650)],
              height: 1,
              color: ink,
            ),
          ),
      ],
    );
  }
}

class _RingPainter extends CustomPainter {
  const _RingPainter({
    required this.progress,
    required this.stripes,
    required this.tones,
  });
  final MedalTones tones;
  final double progress;
  final int stripes;

  @override
  void paint(Canvas canvas, Size size) {
    // Measured on a square of 100.
    final unit = size.width / 100;
    final ring = Rect.fromCircle(
      center: size.center(Offset.zero),
      radius: 46 * unit,
    );
    final gap = 2 * math.pi / stripes;
    final pad = math.min(.10, gap * .26);
    final reached = (progress.clamp(0, 1) * stripes).round();
    for (var i = 0; i < stripes; i++) {
      canvas.drawArc(
        ring,
        -math.pi / 2 + i * gap + pad,
        gap - 2 * pad,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 5 * unit
          ..color = i < reached ? tones.progress : tones.track,
      );
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      progress != old.progress || stripes != old.stripes || tones != old.tones;
}
