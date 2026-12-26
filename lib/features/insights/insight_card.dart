import 'package:material_ui/material_ui.dart';

import '../../theme/zenith_tokens.dart';
import '../../ui/icons.dart';
import '../../ui/surfaces.dart';
import '../../ui/text_scale.dart';

/// Between the parts of a card.
const cardGap = 14.0;

/// The arrow of a card that opens a page.
class CardArrow extends StatelessWidget {
  const CardArrow(this.color, {super.key});
  final Color color;

  @override
  Widget build(BuildContext context) =>
      ZGlyph(ZIcon.next, size: 18, color: color, stroke: 2.4);
}

/// A card that opens a page, with its arrow in the top right corner. The
/// padding is inside the card, so that the arrow keeps the same place with any
/// of them.
class InsightCard extends StatelessWidget {
  const InsightCard({
    required this.child,
    required this.padding,
    required this.onTap,
    this.surface = ZSurface.white,
    this.arrowColor,
    super.key,
  });
  final Widget child;
  final EdgeInsets padding;
  final VoidCallback onTap;
  final ZSurface surface;
  final Color? arrowColor;

  @override
  Widget build(BuildContext context) {
    final z = context.z;
    final arrow =
        arrowColor ??
        switch (surface) {
          ZSurface.night => z.onNight,
          ZSurface.steel => z.steelArrow,
          ZSurface.white => z.inkSoft,
          ZSurface.peach => z.onPeach,
          ZSurface.orange => z.onAccent,
        };
    return ZCard(
      surface: surface,
      padding: EdgeInsets.zero,
      onTap: onTap,
      child: Stack(
        fit: StackFit.passthrough,
        children: [
          Padding(padding: padding, child: child),
          Positioned(top: 16, right: 14, child: CardArrow(arrow)),
        ],
      ),
    );
  }
}

/// The title of a card, clear of its arrow.
class CardTitle extends StatelessWidget {
  const CardTitle(this.title, {this.inset = 0, super.key});
  final String title;

  /// For cards whose padding leaves the title to set its own.
  final double inset;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(inset, 0, inset + 20, 0),
    child: Text(title, style: ZText.label),
  );
}

/// The one number of a card. It shrinks before it would break or be cut.
class BigValue extends StatelessWidget {
  const BigValue(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    alignment: Alignment.centerLeft,
    child: Text(
      text,
      style: ZText.title.copyWith(
        height: 1,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
      textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3),
    ),
  );
}

/// A big number with a few words on its line.
class ValueWithNote extends StatelessWidget {
  const ValueWithNote(this.value, this.note, {super.key});
  final String value;
  final String note;

  @override
  Widget build(BuildContext context) => Wrap(
    crossAxisAlignment: WrapCrossAlignment.end,
    spacing: 8,
    children: [
      BigValue(value),
      Text(note, style: ZText.small.copyWith(height: 1.25)),
    ],
  );
}

/// Two half cards of the same height, one below the other with large text
/// (TY7).
class TilePair extends StatelessWidget {
  const TilePair(this.first, this.second, {super.key});
  final Widget first;
  final Widget second;

  @override
  Widget build(BuildContext context) {
    if (hasLargeText(context)) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: ZSize.gap,
        children: [first, second],
      );
    }
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: ZSize.gap,
        children: [
          Expanded(child: first),
          Expanded(child: second),
        ],
      ),
    );
  }
}

/// A half card: title, a drawing and the number with its line. Spare height
/// goes between them, so that the numbers of a pair stand on one line.
class InsightTile extends StatelessWidget {
  const InsightTile({
    required this.title,
    required this.onTap,
    required this.surface,
    this.graph,
    this.value,
    this.note,
    super.key,
  });
  final String title;
  final VoidCallback onTap;
  final ZSurface surface;

  /// Reaches to the edges of the card.
  final Widget? graph;
  final String? value;
  final String? note;

  static const _side = ZSize.tilePadding;

  Widget _inside(Widget child) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: _side),
    child: child,
  );

  @override
  Widget build(BuildContext context) => InsightCard(
    surface: surface,
    onTap: onTap,
    padding: const EdgeInsets.fromLTRB(0, 14, 0, 16),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: cardGap,
      children: [
        CardTitle(title, inset: _side),
        ?graph,
        if (value case final value?)
          _inside(
            Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 6,
              children: [
                BigValue(value),
                if (note case final note?) Text(note, style: ZText.small),
              ],
            ),
          ),
      ],
    ),
  );
}
