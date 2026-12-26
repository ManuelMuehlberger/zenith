import 'package:material_ui/material_ui.dart';

import '../../theme/palettes.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/icons.dart';
import '../../ui/press.dart';
import 'card_sizes.dart';

/// How the circle before a set looks.
enum SetMarkKind { done, active, open }

/// The circle with the number of a set, or the check of a logged one.
class SetMark extends StatelessWidget {
  const SetMark(
    this.kind, {
    required this.number,
    this.gold = false,
    super.key,
  });
  final SetMarkKind kind;
  final int number;

  /// The check of the set that is a great jump (CO7).
  final bool gold;

  @override
  Widget build(BuildContext context) {
    final z = context.z;
    return Container(
      width: markSize,
      height: markSize,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        boxShadow: gold ? ZShadows.goldGlow : null,
        color: switch (kind) {
          SetMarkKind.done => gold ? z.goldMark : z.grabber,
          SetMarkKind.active => z.accent,
          SetMarkKind.open => null,
        },
        border: kind == SetMarkKind.open
            ? Border.all(color: context.art.running.openMark, width: 2)
            : null,
      ),
      child: kind == SetMarkKind.done
          ? ZGlyph(
              ZIcon.check,
              size: 14,
              color: gold ? z.onAccent : z.ink,
              stroke: 3.4,
            )
          : FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                '$number',
                style: ZText.smallStrong.copyWith(
                  color: kind == SetMarkKind.active
                      ? z.onAccent
                      : z.onNightSoft,
                  fontVariations: ZText.label.fontVariations,
                ),
              ),
            ),
    );
  }
}

/// A set that is not the active one, or a line several sets are folded into.
/// Without [onTap] it is only read.
class SetLineRow extends StatelessWidget {
  const SetLineRow({
    required this.text,
    required this.label,
    this.mark,
    this.strong = false,
    this.onTap,
    this.value,
    this.note,
    super.key,
  });
  final String text;

  /// What a screen reader says.
  final String label;
  final String? value;
  final Widget? mark;

  /// White for what was done, soft for what is still to come.
  final bool strong;
  final VoidCallback? onTap;

  /// Small at the right end, left out where it does not fit.
  final String? note;

  @override
  Widget build(BuildContext context) {
    final row = Padding(
      padding: const EdgeInsets.symmetric(horizontal: cardPad),
      child: Row(
        spacing: markGap,
        children: [
          mark ?? const SizedBox(width: markSize),
          Expanded(child: _words(context)),
        ],
      ),
    );
    if (onTap == null) {
      return Semantics(
        container: true,
        label: label,
        excludeSemantics: true,
        child: row,
      );
    }
    return ZTap(
      label: label,
      value: note == null ? value : '$value, $note',
      onDark: true,
      corner: ZSize.iconCorner,
      onTap: onTap,
      child: SizedBox.expand(child: row),
    );
  }

  Widget _words(BuildContext context) {
    final z = context.z;
    final style = (strong ? ZText.name : ZText.body).copyWith(
      color: strong ? z.onNight : z.onNightSoft,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final main = FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Text(text, style: style),
    );
    final note = this.note;
    if (note == null) return main;
    final soft = ZText.small.copyWith(color: z.onNightSoft);
    return LayoutBuilder(
      builder: (context, box) {
        final needed =
            _widthOf(context, text, style) + _widthOf(context, note, soft);
        if (needed + markGap > box.maxWidth) return main;
        return Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(text, style: style),
            Text(note, style: soft),
          ],
        );
      },
    );
  }

  double _widthOf(BuildContext context, String words, TextStyle style) {
    final painter = TextPainter(
      text: TextSpan(
        text: words,
        style: DefaultTextStyle.of(context).style.merge(style),
      ),
      textDirection: TextDirection.ltr,
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    final width = painter.width;
    painter.dispose();
    return width;
  }
}

/// "Goal" and "Last time" of the active set, small, so that they never look
/// like something to enter.
class GoalLine extends StatelessWidget {
  const GoalLine({
    required this.number,
    required this.goal,
    required this.stacked,
    this.last,
    super.key,
  });
  final int number;
  final String goal;
  final String? last;
  final bool stacked;

  @override
  Widget build(BuildContext context) {
    final texts = [
      _pair(context, 'Goal', goal),
      if (last case final last?) _pair(context, 'Last time', last),
    ];
    return Row(
      spacing: markGap,
      children: [
        SetMark(SetMarkKind.active, number: number),
        Expanded(
          child: stacked
              ? Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: texts,
                )
              : Row(spacing: 20, children: texts),
        ),
      ],
    );
  }

  Widget _pair(BuildContext context, String name, String value) => FittedBox(
    fit: BoxFit.scaleDown,
    alignment: Alignment.centerLeft,
    child: Text.rich(
      TextSpan(
        text: '$name ',
        style: ZText.small.copyWith(color: context.z.onNightSoft),
        children: [
          TextSpan(
            text: value,
            style: ZText.small.copyWith(color: context.z.onNight),
          ),
        ],
      ),
    ),
  );
}
