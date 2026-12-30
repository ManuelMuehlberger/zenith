import 'package:material_ui/material_ui.dart';

import '../../domain/set_kind.dart';
import '../../theme/palettes.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/controls.dart';
import '../../ui/icons.dart';
import '../../ui/press.dart';
import 'card_sizes.dart';

/// How the circle before a set looks.
enum SetMarkKind { done, active, open }

/// The circle with the number of a set, the curve of a warm-up or wind-down,
/// or the check of a logged one.
class SetMark extends StatelessWidget {
  const SetMark(
    this.kind, {
    required this.number,
    this.set = SetKind.normal,
    this.gold = false,
    super.key,
  });
  final SetMarkKind kind;
  final int number;
  final SetKind set;

  /// The check of the set that is a great jump (CO7).
  final bool gold;

  @override
  Widget build(BuildContext context) {
    final z = context.z;
    if (kind != SetMarkKind.done) {
      final active = kind == SetMarkKind.active;
      return ZSetCircle(
        kind: set,
        number: number,
        ink: active ? z.onAccent : z.onNightSoft,
        fill: active ? z.accent : null,
        ring: active ? null : context.art.running.openMark,
      );
    }
    return Container(
      width: markSize,
      height: markSize,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        boxShadow: gold ? ZShadows.goldGlow : null,
        color: gold ? z.goldMark : z.grabber,
      ),
      child: ZGlyph(
        ZIcon.check,
        size: 14,
        color: gold ? z.onAccent : z.ink,
        stroke: 3.4,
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
    this.keepsNote = false,
    this.open,
    this.lead,
    super.key,
  });
  final String text;

  /// A soft word before [text], as "Logged ".
  final String? lead;

  /// Whether what the arrow at the right end opens is open. Null without one.
  final bool? open;

  /// What a screen reader says.
  final String label;
  final String? value;
  final Widget? mark;

  /// White for what was done, soft for what is still to come.
  final bool strong;
  final VoidCallback? onTap;

  /// Small at the right end, left out where it does not fit.
  final String? note;

  /// The note stays, and the text gets smaller beside it.
  final bool keepsNote;

  @override
  Widget build(BuildContext context) {
    final row = Padding(
      padding: const EdgeInsets.symmetric(horizontal: cardPad),
      child: Row(
        spacing: markGap,
        children: [
          mark ?? const SizedBox(width: markSize),
          Expanded(child: _words(context)),
          if (open case final open?) SetArrow(open: open),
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
      value: note == null ? value : [?value, note].join(', '),
      expanded: open,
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
      child: Text.rich(
        TextSpan(
          children: [
            if (lead case final lead?)
              TextSpan(
                text: lead,
                style: ZText.body.copyWith(color: z.onNightSoft),
              ),
            TextSpan(text: text),
          ],
        ),
        style: style,
      ),
    );
    final note = this.note;
    if (note == null) return main;
    final soft = ZText.small.copyWith(color: z.onNightSoft);
    if (keepsNote) {
      return Row(
        spacing: markGap,
        children: [
          Expanded(child: main),
          Text(note, style: soft),
        ],
      );
    }
    return LayoutBuilder(
      builder: (context, box) {
        final needed =
            textWidth(context, text, style) + textWidth(context, note, soft);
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
}

/// How wide [words] are in one line.
double textWidth(BuildContext context, String words, TextStyle style) {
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

/// The arrow that says a set opens, and turns while it is open.
// policy: allow-public-api rows and the circle of the set that is up
class SetArrow extends StatelessWidget {
  const SetArrow({required this.open, super.key});
  final bool open;

  @override
  Widget build(BuildContext context) => AnimatedRotation(
    turns: open ? 0.5 : 0,
    duration: ZMotion.calm(context) ? Duration.zero : ZMotion.fold,
    child: ZGlyph(ZIcon.down, size: setArrowSize, color: context.z.onNight),
  );
}

/// The room a button of 44 takes beside the circle in it.
const _around = (ZSize.touch - markSize) / 2;

/// Tap the active row to change the kind of set. The goal and last result
/// sit between the numbered circle and the same arrow as on the other rows.
class GoalLine extends StatelessWidget {
  const GoalLine({
    required this.kind,
    required this.number,
    required this.name,
    required this.goal,
    required this.stacked,
    required this.open,
    required this.onToggle,
    this.last,
    super.key,
  });
  final SetKind kind;

  /// The number the set has as a normal one.
  final int number;

  /// `Set 2` or `Warm-up`.
  final String name;
  final String goal;
  final String? last;
  final bool stacked;

  /// Whether the small line with the kinds is open.
  final bool open;
  final VoidCallback onToggle;

  static const inset = cardPad - _around;

  @override
  Widget build(BuildContext context) => Stack(
    alignment: Alignment.centerLeft,
    children: [
      Padding(
        padding: const EdgeInsets.only(left: _around),
        child: Row(
          children: [
            ZSetCircle(
              kind: kind,
              number: number,
              ink: context.z.onAccent,
              fill: context.z.accent,
            ),
            const SizedBox(width: markGap),
            Expanded(
              child: kind == SetKind.normal ? _goal(context) : _named(context),
            ),
            const SizedBox(width: arrowGap),
            SetArrow(open: open),
          ],
        ),
      ),
      // Keep Goal and Last time available as separate screen reader text.
      Positioned.fill(
        child: ZTap(
          label: '$name, change the kind of set',
          expanded: open,
          onDark: true,
          corner: ZSize.touch / 2,
          onTap: onToggle,
          child: const SizedBox.expand(),
        ),
      ),
    ],
  );

  Widget _goal(BuildContext context) {
    final texts = [
      _pair(context, 'Goal', goal),
      if (last case final last?) _pair(context, 'Last time', last),
    ];
    return stacked
        ? Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: texts,
          )
        : Row(spacing: goalGap, children: texts);
  }

  Widget _named(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final style = ZText.name.copyWith(color: context.z.onNight);
      final word = FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Text(kind.label, style: style),
      );
      final last = this.last;
      if (last == null) return word;
      final needed =
          textWidth(context, kind.label, style) +
          textWidth(context, 'Last time $last', ZText.small);
      if (needed + 20 > box.maxWidth) return word;
      return Row(
        spacing: 20,
        children: [word, _pair(context, 'Last time', last)],
      );
    },
  );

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
