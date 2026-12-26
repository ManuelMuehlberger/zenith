import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../theme/palettes.dart';
import '../../theme/zenith_tokens.dart';
import '../press.dart';

const _size = 236.0;
const _count = 60;

/// 60 ticks around a value: the cardio clock on dark, and the average workout
/// time on white.
class TickDial extends StatelessWidget {
  const TickDial({
    required this.share,
    required this.value,
    required this.caption,
    this.onTap,
    this.onDark = false,
    super.key,
  });

  /// 1 is a full round. Above 1 the ticks turn white from the start again. On
  /// white, a second round is drawn inside.
  final double share;
  final String value;
  final String caption;
  final VoidCallback? onTap;
  final bool onDark;

  int _ticks(double round) => (round * _count + 1e-6).floor().clamp(0, _count);

  @override
  Widget build(BuildContext context) {
    final z = context.z;
    return Center(
      heightFactor: 1,
      child: SizedBox.square(
        dimension: _size,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Positioned.fill(
              child: RepaintBoundary(
                child: CustomPaint(
                  painter: onDark
                      ? _ClockTicks(
                          full: _ticks(share),
                          over: _ticks(share - 1),
                          on: z.accent,
                          off: FigurePalette.noneOnDark,
                          second: z.onNight,
                        )
                      : _AverageTicks(
                          full: _ticks(share),
                          over: _ticks(share - 1),
                          on: z.accent,
                          off: context.art.chart.dialOff,
                        ),
                ),
              ),
            ),
            _middle(context),
          ],
        ),
      ),
    );
  }

  Widget _middle(BuildContext context) {
    final z = context.z;
    final numbers = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3);
    final text = SizedBox.square(
      dimension: 168,
      child: Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            spacing: 4,
            children: [
              Text(
                value,
                textScaler: numbers,
                style: ZText.number.copyWith(
                  color: onDark ? z.onNight : z.ink,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              Text(
                caption,
                style: ZText.small.copyWith(
                  color: onDark ? z.onNightSoft : z.inkSoft,
                  height: onDark ? null : 1,
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (onTap == null) return MergeSemantics(child: text);
    return ZTap(
      label: 'Time $value, type it in',
      value: caption,
      onDark: onDark,
      corner: 28,
      onTap: onTap,
      child: text,
    );
  }
}

/// Draws one tick, turned to its place [index] around the middle.
void _turned(Canvas canvas, int index, void Function(Canvas) draw) {
  canvas
    ..save()
    ..translate(_size / 2, _size / 2)
    ..rotate(index * 2 * pi / _count);
  draw(canvas);
  canvas.restore();
}

/// Round ticks, every fifth one longer.
class _ClockTicks extends CustomPainter {
  const _ClockTicks({
    required this.full,
    required this.over,
    required this.on,
    required this.off,
    required this.second,
  });
  final int full;
  final int over;
  final Color on;
  final Color off;
  final Color second;

  @override
  void paint(Canvas canvas, Size size) {
    for (var i = 0; i < _count; i++) {
      final paint = Paint()
        ..color = i < over
            ? second
            : i < full
            ? on
            : off
        ..strokeWidth = 4
        ..strokeCap = StrokeCap.round;
      _turned(
        canvas,
        i,
        (canvas) => canvas.drawLine(
          Offset(0, i % 5 == 0 ? -92 : -98),
          const Offset(0, -114),
          paint,
        ),
      );
    }
  }

  @override
  bool shouldRepaint(_ClockTicks old) =>
      old.full != full ||
      old.over != over ||
      old.on != on ||
      old.off != off ||
      old.second != second;
}

/// Ticks of one length. A round above 1 is a thinner ring inside.
class _AverageTicks extends CustomPainter {
  const _AverageTicks({
    required this.full,
    required this.over,
    required this.on,
    required this.off,
  });
  final int full;
  final int over;
  final Color on;
  final Color off;

  @override
  void paint(Canvas canvas, Size size) {
    void ring(int filled, {required Rect tick}) {
      for (var i = 0; i < _count; i++) {
        _turned(
          canvas,
          i,
          (canvas) => canvas.drawRRect(
            RRect.fromRectAndRadius(tick, const Radius.circular(2)),
            Paint()..color = i < filled ? on : off,
          ),
        );
      }
    }

    ring(full, tick: const Rect.fromLTRB(-1.5, -118, 1.5, -100));
    if (over > 0) ring(over, tick: const Rect.fromLTRB(-1, -94, 1, -80));
  }

  @override
  bool shouldRepaint(_AverageTicks old) =>
      old.full != full || old.over != over || old.on != on || old.off != off;
}
