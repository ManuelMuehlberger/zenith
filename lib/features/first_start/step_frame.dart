import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../theme/zenith_tokens.dart';
import '../../ui/controls.dart';
import '../../ui/icons.dart';
import '../../ui/surfaces.dart';

/// A question of the first start: back, the progress, the title, the answer and
/// the button fixed at the bottom. It comes in from the right.
// policy: allow-public-api the frame of the first start steps.
class StepFrame extends StatelessWidget {
  const StepFrame({
    required this.step,
    required this.title,
    required this.onBack,
    required this.child,
    required this.bottom,
    super.key,
  });

  /// 1 to [steps].
  final int step;
  final String title;
  final VoidCallback onBack;
  final Widget child;
  final Widget bottom;

  static const steps = 5;

  /// From the edge of the page to the text.
  static const _inset = ZSize.margin - 4;

  @override
  Widget build(BuildContext context) {
    final calm = ZMotion.calm(context);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: calm ? 1 : 0, end: 1),
      duration: calm ? Duration.zero : ZMotion.page,
      curve: Curves.easeOut,
      builder: (context, shown, page) => ColoredBox(
        color: context.z.page,
        child: Opacity(
          opacity: shown,
          child: Transform.translate(
            offset: Offset(28 * (1 - shown), 0),
            child: page,
          ),
        ),
      ),
      child: ZPage(
        header: _header(context),
        bottom: bottom,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 18),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: _inset),
                child: _Title(title),
              ),
              child,
            ],
          ),
        ],
      ),
    );
  }

  Widget _header(BuildContext context) => Container(
    constraints: const BoxConstraints(minHeight: ZSize.header),
    padding: const EdgeInsets.fromLTRB(6, 6, 20, 6),
    child: Row(
      children: [
        ZIconButton(ZIcon.back, label: 'Back', onPressed: onBack),
        const SizedBox(width: 8),
        Expanded(
          child: Semantics(
            label: 'Step $step of $steps',
            child: Row(
              spacing: 5,
              children: [
                for (var i = 1; i <= steps; i++)
                  Expanded(
                    child: Container(
                      height: 5,
                      decoration: ShapeDecoration(
                        color: i <= step ? context.z.accent : context.z.grabber,
                        shape: const StadiumBorder(),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}

/// The title, broken so that its lines are about as long as each other, as the
/// pictures show it.
class _Title extends StatelessWidget {
  const _Title(this.text);
  final String text;

  double _width(BuildContext context, TextScaler scaler, double most) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: DefaultTextStyle.of(context).style.merge(ZText.title),
      ),
      textDirection: Directionality.of(context),
      textScaler: scaler,
    )..layout(maxWidth: most);
    final lines = painter.computeLineMetrics().length;
    var tooNarrow = math.min(painter.minIntrinsicWidth, most);
    var enough = most;
    while (enough - tooNarrow > 1) {
      final middle = (tooNarrow + enough) / 2;
      painter.layout(maxWidth: middle);
      if (painter.computeLineMetrics().length > lines) {
        tooNarrow = middle;
      } else {
        enough = middle;
      }
    }
    painter.dispose();
    return enough;
  }

  @override
  Widget build(BuildContext context) {
    // A large title grows less (TY6).
    final scaler = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3);
    return Semantics(
      header: true,
      child: LayoutBuilder(
        builder: (context, box) => Align(
          alignment: Alignment.centerLeft,
          child: SizedBox(
            width: _width(context, scaler, box.maxWidth),
            child: Text(text, style: ZText.title, textScaler: scaler),
          ),
        ),
      ),
    );
  }
}
