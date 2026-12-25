import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import '../../theme/zenith_tokens.dart';
import '../../ui/controls.dart';
import '../../ui/icons.dart';
import 'card_sizes.dart';

/// What the card holds for one exercise: the name and the content, which roll
/// with the list, and the button, which stands at the bottom of the card.
class CardFace {
  const CardFace({
    required this.head,
    required this.body,
    required this.foot,
    required this.title,
    required this.content,
    this.button,
    this.reveal = 0,
    this.fill,
  });

  /// Heights of the three parts.
  final double head;
  final double body;
  final double foot;

  final Widget title;
  final Widget content;
  final Widget? button;

  /// How high the filling of a break is, from the bottom. Null fills the card.
  final double? fill;

  /// Where the content must be visible when it does not fit and is scrolled.
  final double reveal;

  double get height => head + body + foot;
}

/// The name of an exercise with its options.
class CardTitle extends StatelessWidget {
  const CardTitle({
    required this.name,
    required this.onOptions,
    this.below,
    this.beside,
    super.key,
  });
  final String name;
  final VoidCallback onOptions;

  /// Under the name, and between the name and the options.
  final Widget? below;
  final Widget? beside;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(cardPad, cardTopPad, 6, 0),
    child: Align(
      alignment: Alignment.topCenter,
      child: Row(
        children: [
          Expanded(
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: ZSize.touch),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [_name(context), ?below],
              ),
            ),
          ),
          ?beside,
          SizedBox(
            height: ZSize.touch,
            child: OverflowBox(
              maxHeight: ZSize.headerButton,
              fit: OverflowBoxFit.deferToChild,
              child: ZIconButton(
                ZIcon.moreVertical,
                label: 'Exercise options',
                onDark: true,
                onPressed: onOptions,
              ),
            ),
          ),
        ],
      ),
    ),
  );

  Widget _name(BuildContext context) => Semantics(
    header: true,
    child: Text(
      name,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: ZText.heading.copyWith(color: context.z.onNight),
    ),
  );
}

/// The title and the content of a face. The content scrolls when the card is
/// lower than it needs, moved by the window.
class FaceView extends StatelessWidget {
  const FaceView({required this.face, required this.scroll, super.key});
  final CardFace face;
  final ScrollController scroll;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      SizedBox(height: face.head, child: face.title),
      Expanded(
        // A padding, so that a card that is still growing does not overflow.
        child: Padding(
          padding: EdgeInsets.only(bottom: face.foot),
          child: SingleChildScrollView(
            controller: scroll,
            physics: const NeverScrollableScrollPhysics(),
            child: SizedBox(height: face.body, child: face.content),
          ),
        ),
      ),
    ],
  );
}
