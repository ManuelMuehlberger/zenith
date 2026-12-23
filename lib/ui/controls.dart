import 'package:material_ui/material_ui.dart';

import '../theme/palettes.dart';
import '../theme/zenith_tokens.dart';
import 'icons.dart';

// Shells from F2 with the final sizes, labels and callbacks. C1 draws them.

/// main: the one main button. second: beside or below it. training: orange,
/// only while a workout runs. quiet: no fill.
enum ZButtonKind { main, second, training, quiet }

/// 56 high. With [onPressed] null, [label] says what is missing.
class ZButton extends StatelessWidget {
  const ZButton(
    this.label, {
    required this.onPressed,
    this.kind = ZButtonKind.main,
    this.icon,
    this.onColor = false,
    this.danger = false,
    super.key,
  });
  final String label;
  final VoidCallback? onPressed;
  final ZButtonKind kind;
  final ZIcon? icon;
  final bool onColor;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final z = context.z;
    final (background, foreground) = switch (kind) {
      _ when onPressed == null => (z.line, z.ink),
      ZButtonKind.main => (z.ink, z.onSelected),
      ZButtonKind.second => (
        onColor ? z.card.withValues(alpha: 0.92) : z.page,
        z.ink,
      ),
      ZButtonKind.training => (z.accent, z.onAccent),
      ZButtonKind.quiet => (z.card.withValues(alpha: 0), z.ink),
    };
    final color = danger ? z.danger : foreground;
    return _Tap(
      label: label,
      onTap: onPressed,
      child: Container(
        constraints: const BoxConstraints(minHeight: ZSize.button),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
        decoration: ShapeDecoration(
          color: background,
          shape: const StadiumBorder(),
        ),
        child: Center(
          heightFactor: 1,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon case final icon?) ...[
                ZGlyph(icon, color: color),
                const SizedBox(width: 8),
              ],
              Flexible(
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  style: ZText.label.copyWith(color: color),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 44 high, for Finish, Skip, +30 s, Undo and Add.
class ZSmallButton extends StatelessWidget {
  const ZSmallButton(
    this.label, {
    required this.onPressed,
    this.onDark = false,
    this.dashed = false,
    super.key,
  });
  final String label;
  final VoidCallback? onPressed;
  final bool onDark;
  final bool dashed;

  @override
  Widget build(BuildContext context) {
    final z = context.z;
    return _Tap(
      label: label,
      onTap: onPressed,
      child: Container(
        constraints: const BoxConstraints(
          minHeight: ZSize.touch,
          minWidth: ZSize.touch,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          color: dashed
              ? null
              : onDark
              ? z.trainingRaised
              : z.page,
          border: dashed ? Border.all(color: z.dashed, width: 2) : null,
          borderRadius: BorderRadius.circular(22),
        ),
        child: Center(
          widthFactor: 1,
          heightFactor: 1,
          child: Text(
            label,
            style: ZText.smallStrong.copyWith(
              color: onDark ? z.onNight : z.ink,
            ),
          ),
        ),
      ),
    );
  }
}

/// 48 circle. [label] is read out.
class ZIconButton extends StatelessWidget {
  const ZIconButton(
    this.icon, {
    required this.label,
    required this.onPressed,
    this.filled = false,
    this.onDark = false,
    super.key,
  });
  final ZIcon icon;
  final String label;
  final VoidCallback? onPressed;
  final bool filled;
  final bool onDark;

  @override
  Widget build(BuildContext context) {
    final z = context.z;
    return _Tap(
      label: label,
      onTap: onPressed,
      child: Container(
        width: ZSize.headerButton,
        height: ZSize.headerButton,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: !filled
              ? null
              : onDark
              ? z.trainingRaised
              : z.card,
          boxShadow: filled && !onDark ? ZShadows.header : null,
        ),
        child: ZGlyph(icon, color: onDark ? z.onNight : z.ink),
      ),
    );
  }
}

class ZChoice<T> {
  const ZChoice(this.value, this.label);
  final T value;
  final String label;
}

/// Two or three choices. Fills the width it gets.
class ZSegments<T> extends StatelessWidget {
  const ZSegments({
    required this.choices,
    required this.selected,
    required this.onChanged,
    this.onDark = false,
    super.key,
  });
  final List<ZChoice<T>> choices;
  final T selected;
  final ValueChanged<T> onChanged;
  final bool onDark;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      for (final choice in choices)
        Expanded(
          child: _Pill(
            label: choice.label,
            selected: choice.value == selected,
            onDark: onDark,
            onTap: () => onChanged(choice.value),
          ),
        ),
    ],
  );
}

/// One row that scrolls sideways and keeps the selected chip visible.
class ZChips<T> extends StatelessWidget {
  const ZChips({
    required this.choices,
    required this.selected,
    required this.onChanged,
    this.leading,
    this.onDark = false,
    super.key,
  });
  final List<ZChoice<T>> choices;
  final T selected;
  final ValueChanged<T> onChanged;
  final Widget? leading;
  final bool onDark;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    child: Row(
      spacing: 8,
      children: [
        ?leading,
        for (final choice in choices)
          _Pill(
            label: choice.label,
            selected: choice.value == selected,
            onDark: onDark,
            onTap: () => onChanged(choice.value),
          ),
      ],
    ),
  );
}

/// A segment or chip.
class _Pill extends StatelessWidget {
  const _Pill({
    required this.label,
    required this.selected,
    required this.onDark,
    required this.onTap,
  });
  final String label;
  final bool selected;
  final bool onDark;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final z = context.z;
    final background = selected
        ? (onDark ? z.card : z.selected)
        : (onDark ? z.nightRaised : z.card);
    final foreground = selected
        ? (onDark ? z.ink : z.onSelected)
        : (onDark ? z.onNight : z.ink);
    return _Tap(
      label: label,
      selected: selected,
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(
          minHeight: ZSize.touch,
          minWidth: ZSize.touch,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(22),
        ),
        child: Center(
          widthFactor: 1,
          heightFactor: 1,
          child: Text(
            label,
            style: ZText.smallStrong.copyWith(color: foreground),
          ),
        ),
      ),
    );
  }
}

class ZSwitch extends StatelessWidget {
  const ZSwitch({
    required this.label,
    required this.value,
    required this.onChanged,
    super.key,
  });
  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => Semantics(
    label: label,
    toggled: value,
    onTap: () => onChanged(!value),
    excludeSemantics: true,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => onChanged(!value),
      child: SizedBox(
        width: 52,
        height: ZSize.touch,
        child: Center(
          child: Container(
            width: 52,
            height: 32,
            padding: const EdgeInsets.all(3),
            alignment: value ? Alignment.centerRight : Alignment.centerLeft,
            decoration: ShapeDecoration(
              color: value ? context.z.ink : context.z.switchOff,
              shape: const StadiumBorder(),
            ),
            child: Container(
              width: 26,
              height: 26,
              decoration: BoxDecoration(
                color: context.z.card,
                shape: BoxShape.circle,
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

/// The mark only. The row it sits in is the button.
class ZRadio extends StatelessWidget {
  const ZRadio({required this.selected, super.key});
  final bool selected;

  @override
  Widget build(BuildContext context) => Semantics(
    checked: selected,
    inMutuallyExclusiveGroup: true,
    child: Container(
      width: 24,
      height: 24,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: selected ? context.z.ink : context.z.dashed,
          width: selected ? 7 : 2,
        ),
      ),
    ),
  );
}

/// Buttons repeat while held. A null callback marks the end of the range.
class ZStepper extends StatelessWidget {
  const ZStepper({
    required this.value,
    required this.lessLabel,
    required this.moreLabel,
    required this.onLess,
    required this.onMore,
    this.size = 44,
    super.key,
  });
  final String value;
  final String lessLabel;
  final String moreLabel;
  final VoidCallback? onLess;
  final VoidCallback? onMore;
  final double size;

  Widget _button(
    BuildContext context,
    ZIcon icon,
    String label,
    VoidCallback? onTap,
  ) => _Tap(
    label: label,
    onTap: onTap,
    child: Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: onTap == null ? context.z.line : context.z.page,
      ),
      child: ZGlyph(icon, color: context.z.ink),
    ),
  );

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      _button(context, ZIcon.less, lessLabel, onLess),
      ConstrainedBox(
        constraints: const BoxConstraints(minWidth: 72),
        child: Text(value, textAlign: TextAlign.center, style: ZText.heading),
      ),
      _button(context, ZIcon.add, moreLabel, onMore),
    ],
  );
}

class ZTextField extends StatelessWidget {
  const ZTextField({
    required this.label,
    required this.controller,
    this.maxLines = 1,
    this.maxLength,
    this.leading,
    this.onChanged,
    super.key,
  });
  final String label;
  final TextEditingController controller;
  final int maxLines;
  final int? maxLength;
  final Widget? leading;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) => Semantics(
    label: label,
    child: TextField(
      controller: controller,
      maxLines: maxLines,
      maxLength: maxLength,
      onChanged: onChanged,
      style: ZText.body,
      decoration: InputDecoration(
        hintText: label,
        prefixIcon: leading,
        counterText: '',
        filled: true,
        fillColor: context.z.page,
        border: OutlineInputBorder(
          borderSide: BorderSide.none,
          borderRadius: BorderRadius.circular(ZSize.fieldCorner),
        ),
      ),
    ),
  );
}

/// A button for screen readers and taps.
class _Tap extends StatelessWidget {
  const _Tap({
    required this.label,
    required this.onTap,
    required this.child,
    this.selected,
  });
  final String label;
  final VoidCallback? onTap;
  final Widget child;
  final bool? selected;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    enabled: onTap != null,
    selected: selected,
    label: label,
    onTap: onTap,
    excludeSemantics: true,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: child,
    ),
  );
}
