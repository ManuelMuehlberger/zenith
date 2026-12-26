import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../domain/profile.dart';
import '../../domain/wording.dart';
import '../../theme/palettes.dart';
import '../../theme/zenith_tokens.dart';
import 'plates.dart';

/// A plate seen from the front with its number. With [off] only its dashed
/// outline is left. It is silent: the control around it says what it does.
class PlateFace extends StatelessWidget {
  const PlateFace({
    required this.weight,
    required this.unit,
    this.colours = PlateColours.zenith,
    this.size = 54,
    this.off = false,
    super.key,
  });
  final double weight;
  final WeightUnit unit;
  final PlateColours colours;
  final double size;
  final bool off;

  @override
  Widget build(BuildContext context) {
    final z = context.z;
    final (fill, ink) = plateLook(colours, weight, unit);
    final number = numberText(weight);
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: size,
        child: CustomPaint(
          painter: off
              ? _Outline(z.dashed)
              : _Face(fill, light: ink == z.onPaper, shadow: z.shadow),
          child: Padding(
            padding: const EdgeInsets.all(6),
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  number,
                  // Four characters are written a little smaller.
                  style: ZText.label.copyWith(
                    fontSize: number.length > 3 ? 14 : null,
                    color: off ? z.inkSoft : ink,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Face extends CustomPainter {
  const _Face(this.fill, {required this.light, required this.shadow});
  final Color fill;
  final bool light;
  final Color shadow;

  @override
  void paint(Canvas canvas, Size size) {
    final middle = size.center(Offset.zero);
    final radius = size.width / 2;
    Paint ring(Color color, double width) => Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = width;
    canvas
      ..drawCircle(
        middle + const Offset(0, 2),
        radius,
        Paint()
          ..color = shadow.withValues(alpha: 0.22)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.5),
      )
      ..drawCircle(middle, radius, Paint()..color = fill)
      ..drawCircle(
        middle,
        radius - 2.5,
        ring(light ? PlatePalette.ringOnLight : PlatePalette.ringOnDark, 5),
      )
      ..drawCircle(middle, radius - 0.5, ring(PlatePalette.faceEdge, 1));
  }

  @override
  bool shouldRepaint(_Face old) =>
      old.fill != fill || old.light != light || old.shadow != shadow;
}

class _Outline extends CustomPainter {
  const _Outline(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final circle = (Offset.zero & size).deflate(1);
    final dashes = (circle.width * pi / 9).round();
    final turn = 2 * pi / dashes;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    for (var dash = 0; dash < dashes; dash++) {
      canvas.drawArc(circle, dash * turn, turn * 0.6, false, paint);
    }
  }

  @override
  bool shouldRepaint(_Outline old) => old.color != color;
}
