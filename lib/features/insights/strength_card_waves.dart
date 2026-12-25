import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../domain/insights.dart';
import '../../domain/strength_waves.dart';
import '../../theme/palettes.dart';

/// The waves of the card for "All", in units of a card 366 wide and 180 high.
/// Heavier and further apart the more was gained.
class CardWaves {
  CardWaves(List<ExerciseStrength> exercises, DateTime today) {
    if (exercises.isEmpty) return;
    final span = WaveSpan(exercises, Timeframe.all, today);
    final grown = anyRepeated(exercises);
    final chosen = mostDone(exercises, count);
    final colors = _colors(exercises, chosen, span);
    final all = growthOf(
      grown
          ? [
              for (var i = 1; i <= 24; i++)
                _average(exercises, span.dayAt(i / 24)),
            ]
          : const [1],
    );
    for (final (i, exercise) in chosen.indexed) {
      final own = growthOf(
        grown
            ? [
                for (var s = 0; s < 24; s++)
                  s == 0 ? 1.0 : ratioOn(exercise, span.dayAt(s / 23)),
              ]
            : const [1],
      );
      final place = chosen.length > 1 ? i / (chosen.length - 1) : 0.5;
      waves.add((
        color: colors[exercise]!,
        points: [
          for (var k = 0; k <= waveSteps; k++)
            _point(i, place, k / waveSteps, all, own),
        ],
      ));
    }
  }

  static const count = 12;

  final waves = <({Color color, List<(Offset, double)> points})>[];

  static double _average(List<ExerciseStrength> list, DateTime day) =>
      list.fold(0.0, (sum, e) => sum + ratioOn(e, day)) / list.length;

  static (Offset, double) _point(
    int i,
    double place,
    double u,
    double Function(double) all,
    double Function(double) own,
  ) {
    final spread = 46 + (176 - 46) * math.pow(all(u), 1.1) * math.pow(u, 1.2);
    final swell =
        30 *
        own(u) *
        math.pow(u, 0.8) *
        math.sin(u * (10 + (i * 5 % 7)) + i * 2.1);
    return (
      Offset(-2 + u * 372, 75 + (place - 0.5) * spread + swell),
      1.6 + 7.5 * own(u) * u,
    );
  }

  /// Those of the page with all time have the colours of their rank there.
  static Map<ExerciseStrength, Color> _colors(
    List<ExerciseStrength> exercises,
    List<ExerciseStrength> chosen,
    WaveSpan span,
  ) {
    double gain(ExerciseStrength e) => ratioOn(e, span.today);
    final top = pickWaves(exercises, span)
      ..sort((a, b) => gain(b).compareTo(gain(a)));
    final colors = {for (final (i, e) in top.indexed) e: WavePalette.ranked[i]};
    var next = 0;
    for (final e in chosen) {
      colors.putIfAbsent(
        e,
        () => WavePalette.others[next++ % WavePalette.others.length],
      );
    }
    return colors;
  }
}

/// The picture of [CardWaves], worked out only for other exercises or another
/// day and kept apart from the repaints of the card around it.
class CardWavesPicture extends StatefulWidget {
  const CardWavesPicture(this.exercises, this.today, {super.key});
  final List<ExerciseStrength> exercises;
  final DateTime today;

  @override
  State<CardWavesPicture> createState() => _CardWavesPictureState();
}

class _CardWavesPictureState extends State<CardWavesPicture> {
  late CardWaves _waves = CardWaves(widget.exercises, widget.today);

  @override
  void didUpdateWidget(CardWavesPicture old) {
    super.didUpdateWidget(old);
    if (identical(old.exercises, widget.exercises) &&
        DateUtils.isSameDay(old.today, widget.today)) {
      return;
    }
    _waves = CardWaves(widget.exercises, widget.today);
  }

  @override
  Widget build(BuildContext context) =>
      RepaintBoundary(child: CustomPaint(painter: StrengthCardPainter(_waves)));
}

class StrengthCardPainter extends CustomPainter {
  const StrengthCardPainter(this.picture);
  final CardWaves picture;

  @override
  void paint(Canvas canvas, Size size) {
    final sx = size.width / 366;
    for (final (:color, :points) in picture.waves) {
      final paint = Paint()
        ..color = color
        ..strokeCap = StrokeCap.round;
      for (var k = 1; k < points.length; k++) {
        final ((from, _), (to, width)) = (points[k - 1], points[k]);
        canvas.drawLine(
          Offset(from.dx * sx, from.dy),
          Offset(to.dx * sx, to.dy),
          paint..strokeWidth = width,
        );
      }
    }
  }

  @override
  bool shouldRepaint(StrengthCardPainter old) =>
      !identical(picture, old.picture);
}
