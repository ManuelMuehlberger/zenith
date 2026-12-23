import 'package:material_ui/material_ui.dart';

import '../../theme/palettes.dart';
import '../../theme/zenith_tokens.dart';

enum RailMark { done, current, open, add, none }

/// The line with a mark left of every row of a running workout.
///
/// The [child] starts 52 from the left edge of the rail, so the rail is used
/// across the whole page width. [onDark] is the open exercise: its header has
/// the mark [RailMark.current] without a [number], its sets have one.
class ExerciseRail extends StatelessWidget {
  const ExerciseRail({
    required this.child,
    required this.mark,
    this.first = false,
    this.last = false,
    this.restShare,
    this.onDark = false,
    this.number,
    this.markAt,
    super.key,
  });
  final Widget child;
  final RailMark mark;
  final bool first;
  final bool last;

  /// Not null while this row is the rest: the line is orange and dotted.
  final double? restShare;
  final bool onDark;

  /// The set number in the mark of a current or open set.
  final int? number;

  /// How far from the top the mark sits. Without it, in the middle.
  final double? markAt;

  @override
  Widget build(BuildContext context) {
    final z = context.z;
    final resting = restShare != null;
    final header = mark == RailMark.current && number == null;
    return CustomPaint(
      painter: _Rail(
        line: resting
            ? z.accent
            : onDark && !header
            ? ChartPalette.rail
            : z.dashed,
        dotted: resting,
        first: first,
        last: last,
        markAt: markAt,
        mark: mark,
        look: _look(z),
        number: number,
        scaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3),
      ),
      child: Padding(padding: const EdgeInsets.only(left: 52), child: child),
    );
  }

  _Look? _look(ZColors z) => switch (mark) {
    RailMark.none => null,
    RailMark.current when number == null => (
      size: 20.0,
      fill: z.training,
      edge: z.accent,
      edgeWidth: 5.0,
      ink: z.accent,
    ),
    RailMark.current => (
      size: 26.0,
      fill: z.accent,
      edge: z.accent,
      edgeWidth: 0.0,
      ink: z.onAccent,
    ),
    RailMark.done => (
      size: onDark ? 26.0 : 20.0,
      fill: onDark ? z.onNight : z.ink,
      edge: z.ink,
      edgeWidth: 0.0,
      ink: onDark ? z.ink : z.page,
    ),
    RailMark.open => (
      size: onDark ? 26.0 : 14.0,
      fill: onDark ? z.training : z.page,
      edge: onDark ? z.onNightSoft : z.dashed,
      edgeWidth: 2.0,
      ink: z.onNightSoft,
    ),
    RailMark.add => (
      size: onDark ? 26.0 : 22.0,
      fill: onDark ? z.training : z.page,
      edge: onDark ? z.onNightSoft : z.ink,
      edgeWidth: 2.0,
      ink: onDark ? z.onNight : z.ink,
    ),
  };
}

typedef _Look = ({
  double size,
  Color fill,
  Color edge,
  double edgeWidth,
  Color ink,
});

class _Rail extends CustomPainter {
  const _Rail({
    required this.line,
    required this.dotted,
    required this.first,
    required this.last,
    required this.markAt,
    required this.mark,
    required this.look,
    required this.number,
    required this.scaler,
  });
  final Color line;
  final bool dotted;
  final bool first;
  final bool last;
  final double? markAt;
  final RailMark mark;
  final _Look? look;
  final int? number;
  final TextScaler scaler;

  @override
  void paint(Canvas canvas, Size size) {
    final middle = markAt ?? size.height / 2;
    _paintLine(canvas, first ? middle : 0, last ? middle : size.height);
    final look = this.look;
    if (look == null) return;
    final centre = Offset(26, middle);
    canvas.drawCircle(centre, look.size / 2, Paint()..color = look.fill);
    if (look.edgeWidth > 0) {
      canvas.drawCircle(
        centre,
        (look.size - look.edgeWidth) / 2,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = look.edgeWidth
          ..color = look.edge,
      );
    }
    _paintSign(canvas, centre, look);
  }

  void _paintLine(Canvas canvas, double top, double bottom) {
    final paint = Paint()..color = line;
    if (!dotted) {
      canvas.drawRect(Rect.fromLTRB(25, top, 27, bottom), paint);
      return;
    }
    for (var y = top + 1; y < bottom; y += 4) {
      canvas.drawCircle(Offset(26, y), 1, paint);
    }
  }

  /// A check, a plus or the set number inside the mark.
  void _paintSign(Canvas canvas, Offset centre, _Look look) {
    if (number case final number?) {
      final painter = TextPainter(
        text: TextSpan(
          text: '$number',
          style: ZText.tiny.copyWith(
            color: look.ink,
            height: 1,
            fontVariations: const [FontVariation('wght', 750)],
          ),
        ),
        textDirection: TextDirection.ltr,
        textScaler: scaler,
      )..layout();
      painter
        ..paint(canvas, centre - painter.size.center(Offset.zero))
        ..dispose();
      return;
    }
    // Paths of the icons on their 24 grid.
    final (path, width, stroke) = switch (mark) {
      RailMark.done => (
        Path()
          ..moveTo(5, 12.5)
          ..lineTo(10, 17.5)
          ..lineTo(19, 7),
        look.size == 20 ? 12.0 : 14.0,
        3.4,
      ),
      RailMark.add => (
        Path()
          ..moveTo(12, 5)
          ..lineTo(12, 19)
          ..moveTo(5, 12)
          ..lineTo(19, 12),
        14.0,
        3.0,
      ),
      _ => (null, 0.0, 0.0),
    };
    if (path == null) return;
    canvas
      ..save()
      ..translate(centre.dx - width / 2, centre.dy - width / 2)
      ..scale(width / 24)
      ..drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..color = look.ink,
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_Rail old) =>
      old.line != line ||
      old.dotted != dotted ||
      old.first != first ||
      old.last != last ||
      old.markAt != markAt ||
      old.mark != mark ||
      old.look != look ||
      old.number != number ||
      old.scaler != scaler;
}
