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
  const SetMark(this.kind, {required this.number, super.key});
  final SetMarkKind kind;
  final int number;

  @override
  Widget build(BuildContext context) {
    final z = context.z;
    return Container(
      width: markSize,
      height: markSize,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: switch (kind) {
          SetMarkKind.done => z.grabber,
          SetMarkKind.active => z.accent,
          SetMarkKind.open => null,
        },
        border: kind == SetMarkKind.open
            ? Border.all(color: ChartPalette.rail, width: 2)
            : null,
      ),
      child: kind == SetMarkKind.done
          ? ZGlyph(ZIcon.check, size: 14, color: z.onAccent, stroke: 3.4)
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

  @override
  Widget build(BuildContext context) {
    final z = context.z;
    final row = Padding(
      padding: const EdgeInsets.symmetric(horizontal: cardPad),
      child: Row(
        spacing: markGap,
        children: [
          mark ?? const SizedBox(width: markSize),
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                text,
                style: (strong ? ZText.name : ZText.body).copyWith(
                  color: strong ? z.onNight : z.onNightSoft,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ),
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
      value: value,
      onDark: true,
      corner: ZSize.iconCorner,
      onTap: onTap,
      child: SizedBox.expand(child: row),
    );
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
