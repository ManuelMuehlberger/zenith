import 'package:material_ui/material_ui.dart';

import '../../theme/zenith_tokens.dart';

/// Lets a drawing on a card go on above what is shown, and with [below] also
/// under it. To the sides it may reach over the padding of a sheet.
class FadingEdges extends StatelessWidget {
  const FadingEdges({required this.child, this.below = false, super.key});
  final Widget child;
  final bool below;

  static const _beside = 20.0;

  @override
  Widget build(BuildContext context) {
    final card = context.z.card;
    final clear = card.withValues(alpha: 0);
    return ClipRect(
      clipper: const _OnlyAboveAndBelow(),
      child: Stack(
        fit: StackFit.expand,
        clipBehavior: Clip.none,
        children: [
          child,
          Positioned.fill(
            left: -_beside,
            right: -_beside,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [card, clear, clear, if (below) card else clear],
                    stops: const [0, .13, .87, 1],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _OnlyAboveAndBelow extends CustomClipper<Rect> {
  const _OnlyAboveAndBelow();

  @override
  Rect getClip(Size size) => Rect.fromLTRB(
    -FadingEdges._beside,
    0,
    size.width + FadingEdges._beside,
    size.height,
  );

  @override
  bool shouldReclip(_OnlyAboveAndBelow old) => false;
}
