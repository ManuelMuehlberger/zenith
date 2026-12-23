import 'package:material_ui/material_ui.dart';

import '../../theme/palettes.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/charts/medal_face.dart';

/// The medal of the first workout: ink and without a unit, as in the picture,
/// which `Medal` cannot draw.
class FirstDisc extends StatelessWidget {
  const FirstDisc({required this.size, super.key});
  final double size;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        boxShadow: ZShadows.medal,
      ),
      child: CustomPaint(
        painter: _DiscPainter(context.z.ink),
        child: SizedBox.expand(
          child: Center(
            child: Text(
              '1',
              // Part of the drawing, like the number of every medal.
              textScaler: TextScaler.noScaling,
              style: ZText.number.copyWith(
                color: context.z.onNight,
                shadows: const [
                  Shadow(color: MedalPalette.embossDark, offset: Offset(0, -1)),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class _DiscPainter extends CustomPainter {
  const _DiscPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    paintDisc(canvas, rect, color);
    // Light from above, shade at the lower edge.
    _inset(canvas, rect, const Offset(0, 2), 2, MedalPalette.highlight);
    _inset(canvas, rect, const Offset(0, -4), 6, MedalPalette.shade);
  }

  void _inset(
    Canvas canvas,
    Rect rect,
    Offset offset,
    double blur,
    Color color,
  ) {
    final hole = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(rect.inflate(20))
      ..addOval(rect.shift(offset));
    canvas
      ..save()
      ..clipPath(Path()..addOval(rect))
      ..drawPath(
        hole,
        Paint()
          ..color = color
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, blur / 2),
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_DiscPainter old) => color != old.color;
}
