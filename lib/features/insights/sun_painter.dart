import 'package:material_ui/material_ui.dart';

import '../../theme/palettes.dart';
import 'sun_layout.dart';
import 'sun_names.dart';

/// The sky, the sun in its bottom left corner and the mountain before it. With a
/// [picked] period its ring and its part of the mountain are lit.
class SunPainter extends CustomPainter {
  SunPainter({
    required this.layout,
    required this.names,
    required this.tones,
    this.picked,
  });
  final SunLayout layout;
  final List<LayerName> names;
  final SunTones tones;
  final int? picked;

  /// What the other rings keep of their colour.
  static const _dimmed = 0.45;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = tones.sky);
    if (layout.report.first == null) return;
    _sun(canvas);
    for (var layer = SunPalette.layers.length - 1; layer >= 0; layer--) {
      canvas.drawPath(
        layout.layerPath(layer),
        Paint()..color = SunPalette.layers[layer],
      );
    }
    if (picked case final index?) {
      canvas.drawPath(layout.band(index), Paint()..color = SunPalette.light);
      return;
    }
    for (final name in names) {
      final text = nameText(name.text, name.layer, name.scaler);
      canvas
        ..save()
        ..translate(name.at.dx, name.at.dy)
        ..rotate(name.angle);
      text.paint(
        canvas,
        Offset(
          -text.width,
          -text.computeDistanceToActualBaseline(TextBaseline.alphabetic),
        ),
      );
      canvas.restore();
      text.dispose();
    }
  }

  Color _pieceColor(SunArc arc) =>
      Color.lerp(tones.faint, SunPalette.light, arc.brightness)!;

  void _sun(Canvas canvas) {
    final centre = layout.centre;
    canvas
      ..save()
      ..clipRect(Rect.fromLTWH(0, 0, layout.width, layout.height))
      ..drawCircle(centre, layout.core, Paint()..color = SunPalette.light);
    final line = Paint()..style = PaintingStyle.stroke;
    for (final (index, ring) in layout.rings.indexed) {
      final bounds = Rect.fromCircle(center: centre, radius: ring.radius);
      line.strokeWidth = ring.width;
      for (final arc in ring.arcs) {
        line.color = picked == index && !ring.empty
            ? SunPalette.picked
            : _pieceColor(arc).withValues(
                alpha: picked == null || picked == index ? 1 : _dimmed,
              );
        canvas.drawArc(bounds, arc.start, arc.sweep, false, line);
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(SunPainter old) =>
      layout != old.layout ||
      names != old.names ||
      tones != old.tones ||
      picked != old.picked;
}
