import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../theme/palettes.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/charts/disc_face.dart';
import '../../ui/press.dart';

const _most = 7;
const _disc = 46.0;
const _height = 64.0;

/// The number of workouts a week: large, and as one disc each.
// policy: allow-public-api a step of the first start.
class GoalStep extends StatelessWidget {
  const GoalStep({required this.goal, required this.onChanged, super.key});

  /// 1 to 7.
  final int goal;
  final ValueChanged<int> onChanged;

  /// The number is 88 high, the only size of its own (TY1).
  static const _numberHeight = 88.0;

  static String _words(int count) =>
      count == 1 ? 'workout a week' : 'workouts a week';

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const SizedBox(height: 40),
      ExcludeSemantics(
        child: SizedBox(
          height: _numberHeight,
          child: FittedBox(
            child: Text(
              '$goal',
              style: ZText.number,
              textScaler: TextScaler.noScaling,
            ),
          ),
        ),
      ),
      const SizedBox(height: 6),
      Semantics(
        liveRegion: true,
        label: '$goal ${_words(goal)}',
        excludeSemantics: true,
        child: Text(
          _words(goal),
          textAlign: TextAlign.center,
          style: ZText.body,
        ),
      ),
      const SizedBox(height: 34),
      LayoutBuilder(
        builder: (context, box) {
          // Narrower than a finger, the discs wrap. The hair less keeps
          // seven in a row despite rounding.
          final width = math.max(ZSize.touch, box.maxWidth / _most - 0.01);
          return Wrap(
            alignment: WrapAlignment.center,
            children: [
              for (var count = 1; count <= _most; count++)
                _button(context, count, width),
            ],
          );
        },
      ),
    ],
  );

  Widget _button(BuildContext context, int count, double width) => ZTap(
    label: '$count ${_words(count)}',
    selected: count == goal,
    corner: _disc / 2,
    onTap: () => onChanged(count),
    child: SizedBox(
      width: width,
      height: _height,
      child: Center(
        child: CustomPaint(
          size: Size.square(math.min(_disc, width)),
          painter: _Disc(
            full: count <= goal,
            open: context.z.dashed,
            shadow: context.art.shadows.medal.single.scale(0.5),
          ),
        ),
      ),
    ),
  );
}

class _Disc extends CustomPainter {
  const _Disc({required this.full, required this.open, required this.shadow});
  final bool full;
  final Color open;
  final BoxShadow shadow;

  static const _dashes = 20;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    if (full) {
      canvas.drawCircle(
        rect.center + shadow.offset,
        rect.width / 2,
        shadow.toPaint(),
      );
      paintDisc(canvas, rect, DiscPalette.face);
      return;
    }
    final ring = rect.deflate(1);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = open;
    const step = 2 * math.pi / _dashes;
    for (var i = 0; i < _dashes; i++) {
      canvas.drawArc(ring, i * step, step * 0.6, false, paint);
    }
  }

  @override
  bool shouldRepaint(_Disc old) =>
      full != old.full || open != old.open || shadow != old.shadow;
}
