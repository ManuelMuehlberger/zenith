import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../domain/wording.dart';
import '../../theme/palettes.dart';
import '../../theme/zenith_tokens.dart';
import 'medal_face.dart';

/// One orange disc per workout this week, dashed for open ones. The disc
/// [landing] drops in once.
class GoalDiscs extends StatelessWidget {
  const GoalDiscs({
    required this.done,
    required this.goal,
    this.landing,
    super.key,
  });
  final int done;
  final int goal;
  final int? landing;

  static const _size = 43.0;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    label: '$done of ${countText(goal, 'workout')} this week',
    child: Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (var index = 0; index < math.max(done, goal); index++)
          index == landing && index < done
              ? _dropping(context, _disc(context, true))
              : _disc(context, index < done),
      ],
    ),
  );

  Widget _disc(BuildContext context, bool full) => RepaintBoundary(
    child: CustomPaint(
      size: const Size.square(_size),
      painter: full
          ? const _DiscPainter(MedalPalette.record)
          : _OpenDiscPainter(context.z.dashed),
    ),
  );

  Widget _dropping(BuildContext context, Widget disc) =>
      TweenAnimationBuilder<double>(
        tween: Tween(begin: ZMotion.calm(context) ? 1 : 0, end: 1),
        duration: ZMotion.calm(context) ? Duration.zero : ZMotion.drop,
        curve: ZMotion.overshoot,
        builder: (context, t, child) => Transform.translate(
          offset: Offset(0, -70 * (1 - t)),
          child: Opacity(opacity: t.clamp(0, 1), child: child),
        ),
        child: disc,
      );
}

class _DiscPainter extends CustomPainter {
  const _DiscPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) =>
      paintDisc(canvas, Offset.zero & size, color);

  @override
  bool shouldRepaint(_DiscPainter old) => color != old.color;
}

class _OpenDiscPainter extends CustomPainter {
  const _OpenDiscPainter(this.color);
  final Color color;

  static const _dashes = 18;

  @override
  void paint(Canvas canvas, Size size) {
    final ring = (Offset.zero & size).deflate(1);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = color;
    const step = 2 * math.pi / _dashes;
    for (var i = 0; i < _dashes; i++) {
      canvas.drawArc(ring, i * step, step * 0.6, false, paint);
    }
  }

  @override
  bool shouldRepaint(_OpenDiscPainter old) => color != old.color;
}
