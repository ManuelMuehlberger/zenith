/// The picture of the page: the moving mouths, the line that joins the columns
/// and the dates below.
library;

import 'package:material_ui/material_ui.dart';

import '../../domain/mood.dart';
import '../../domain/wording.dart';
import '../../theme/palettes.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/mood_mouths.dart';
import 'mood_layout.dart';

/// The part of the hero the canvas covers: from [moodArtTop] down, with the
/// dates at its end. The mouths are placed as on the whole hero.
const moodArtTop = 90.0;
const moodArtHeight = 336.0;
const _axis = moodBottom + 26;

/// The mouths between [from] and [to] at [t], each starting a little later
/// than the one before it.
List<Mouth> movedMouths(List<Mouth> from, List<Mouth> to, double t) {
  if (t >= 1 || from.length != to.length) return to;
  return [
    for (var i = 0; i < to.length; i++)
      Mouth.lerp(
        from[i],
        to[i],
        Curves.easeInOut.transform(
          (t * 1.5 - i / to.length * 0.5).clamp(0.0, 1.0),
        ),
      ),
  ];
}

class MoodArtPainter extends CustomPainter {
  MoodArtPainter({
    required this.mouths,
    required this.layout,
    required this.span,
    required this.under,
    required this.scaler,
    required this.ink,
  });
  final List<Mouth> mouths;
  final MoodLayout layout;
  final MoodSpan span;

  /// How visible the line and the dates are.
  final double under;
  final TextScaler scaler;
  final Color ink;

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..save()
      ..translate(0, -moodArtTop);
    if (under > 0 && span.entries.length > 1) {
      _line(canvas);
      _dates(canvas, size.width);
    }
    paintMouths(canvas, mouths);
    canvas.restore();
  }

  void _line(Canvas canvas) {
    final columns = layout.columns;
    if (columns.length < 2) return;
    final path = Path()..moveTo(columns.first.at.dx, columns.first.at.dy);
    for (var i = 1; i < columns.length; i++) {
      final (a, b) = (columns[i - 1].at, columns[i].at);
      if (columns[i].afterBreak) {
        path.moveTo(b.dx, b.dy);
        continue;
      }
      final mid = (a.dx + b.dx) / 2;
      path.cubicTo(mid, a.dy, mid, b.dy, b.dx, b.dy);
    }
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        // No thicker with many columns, or it hides the mouths on it.
        ..strokeWidth = 5
        ..color = MoodPalette.line.withValues(alpha: under),
    );
  }

  TextPainter _text(String text) => TextPainter(
    text: TextSpan(
      text: text,
      style: ZText.tiny.copyWith(color: ink.withValues(alpha: under)),
    ),
    textDirection: TextDirection.ltr,
    textScaler: scaler,
  )..layout();

  /// First day and today at the ends, then years or months where they fit.
  void _dates(Canvas canvas, double width) {
    final start = span.start;
    final long = span.days > 300;
    final first = _text(
      long
          ? '${monthName(start).substring(0, 3)} ${start.year}'
          : dateText(start, span.today),
    );
    final last = _text('Today');
    void write(TextPainter text, double left) {
      text.paint(
        canvas,
        Offset(
          left,
          _axis - text.computeDistanceToActualBaseline(TextBaseline.alphabetic),
        ),
      );
    }

    write(first, moodSide + 2);
    write(last, width - moodSide - 2 - last.width);
    var free = moodSide + 2 + first.width + 8;
    final end = width - moodSide - 2 - last.width - 8;
    for (final (label, day) in _marks()) {
      final text = _text(label);
      final days = day.difference(start).inHours / 24;
      final left = moodX(span, days.roundToDouble(), width) - text.width / 2;
      if (left >= free && left + text.width <= end) {
        write(text, left);
        free = left + text.width + 8;
      }
      text.dispose();
    }
    first.dispose();
    last.dispose();
  }

  List<(String, DateTime)> _marks() {
    final start = span.start;
    final today = span.today;
    if (span.days > 300) {
      return [
        for (var year = start.year + 1; year <= today.year; year++)
          ('$year', DateTime(year)),
      ];
    }
    if (span.days <= 100) return const [];
    return [
      for (
        var month = DateTime(start.year, start.month + 1);
        !month.isAfter(today);
        month = DateTime(month.year, month.month + 1)
      )
        (monthName(month).substring(0, 3), month),
    ];
  }

  @override
  bool shouldRepaint(MoodArtPainter old) =>
      old.mouths != mouths || old.under != under || old.layout != layout;
}
