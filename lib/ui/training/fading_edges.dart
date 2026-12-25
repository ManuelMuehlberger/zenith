import 'package:material_ui/material_ui.dart';

import '../../theme/zenith_tokens.dart';

/// Lets a drawing on a card go on above what is shown, and with [below] also
/// under it.
class FadingEdges extends StatelessWidget {
  const FadingEdges({required this.child, this.below = false, super.key});
  final Widget child;
  final bool below;

  @override
  Widget build(BuildContext context) {
    final card = context.z.card;
    final clear = card.withValues(alpha: 0);
    return ClipRect(
      child: Stack(
        fit: StackFit.expand,
        children: [
          child,
          IgnorePointer(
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
        ],
      ),
    );
  }
}
