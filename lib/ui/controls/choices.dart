part of '../controls.dart';

class ZChoice<T> {
  const ZChoice(this.value, this.label);
  final T value;
  final String label;
}

/// Two or three choices. Fills the width it gets, or with [hug] is only as
/// wide as its labels need, with [labelPadding] beside each.
///
/// The track is the quiet fill, for a card. [onPage] makes it white,
/// [onColor] see-through white for a coloured card.
class ZSegments<T> extends StatelessWidget {
  const ZSegments({
    required this.choices,
    required this.selected,
    required this.onChanged,
    this.onDark = false,
    this.onPage = false,
    this.onColor = false,
    this.hug = false,
    this.labelPadding = 18,
    super.key,
  });
  final List<ZChoice<T>> choices;
  final T selected;
  final ValueChanged<T> onChanged;
  final bool onDark;
  final bool onPage;
  final bool onColor;
  final bool hug;
  final double labelPadding;

  Color _track(ZColors z) {
    if (onDark) return z.trainingRaised;
    if (onColor) return z.card.withValues(alpha: 0.6);
    return onPage ? z.card : z.fill;
  }

  Widget _segment(BuildContext context, ZChoice<T> choice) {
    final z = context.z;
    final on = choice.value == selected;
    return _Pill(
      label: choice.label,
      selected: on,
      onDark: onDark,
      onTap: () => onChanged(choice.value),
      fill: on ? (onDark ? z.paper : z.selected) : null,
      color: on
          ? (onDark ? z.onPaper : z.onSelected)
          : (onDark ? z.onNight : z.ink),
      padding: EdgeInsets.symmetric(horizontal: hug ? labelPadding : 8),
    );
  }

  /// How much of the width a segment gets. Hugging ones share by their natural
  /// width, so that the track is measured as wide as it is drawn.
  int _share(BuildContext context, ZChoice<T> choice) {
    if (!hug) return 1;
    final text = TextPainter(
      text: TextSpan(
        text: choice.label,
        style: DefaultTextStyle.of(context).style.merge(ZText.smallStrong),
      ),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    final width = math.max(ZSize.touch, text.width + 2 * labelPadding);
    text.dispose();
    return width.ceil();
  }

  @override
  Widget build(BuildContext context) {
    final track = Container(
      padding: EdgeInsets.all(hug ? 0 : 2),
      decoration: BoxDecoration(
        color: _track(context.z),
        borderRadius: BorderRadius.circular(hug ? 22 : 24),
      ),
      // All segments stay as high as the one with the most lines.
      child: IntrinsicHeight(
        child: Row(
          mainAxisSize: hug ? MainAxisSize.min : MainAxisSize.max,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final choice in choices)
              Flexible(
                flex: _share(context, choice),
                fit: hug ? FlexFit.loose : FlexFit.tight,
                child: _segment(context, choice),
              ),
          ],
        ),
      ),
    );
    if (!hug) return track;
    return Align(
      alignment: AlignmentDirectional.centerStart,
      heightFactor: 1,
      child: track,
    );
  }
}

/// A single chip, such as the one that opens the equipment filter. [icon]
/// stands after the label.
class ZChip extends StatelessWidget {
  const ZChip(
    this.label, {
    required this.onPressed,
    this.selected,
    this.icon,
    this.expanded,
    this.onDark = false,
    super.key,
  });
  final String label;
  final VoidCallback onPressed;

  /// For a chip that shows something below it: an arrow says whether that is
  /// open. It takes the place of [icon].
  final bool? expanded;

  /// Null for a chip that opens something.
  final bool? selected;
  final ZIcon? icon;
  final bool onDark;

  @override
  Widget build(BuildContext context) {
    final z = context.z;
    final on = selected ?? false;
    return _Pill(
      label: label,
      selected: selected,
      onDark: onDark,
      onTap: onPressed,
      icon: expanded == null ? icon : ZIcon.down,
      expanded: expanded,
      fill: on
          ? (onDark ? z.paper : z.selected)
          : (onDark ? z.nightRaised : z.card),
      color: on
          ? (onDark ? z.onPaper : z.onSelected)
          : (onDark ? z.onNight : z.ink),
      padding: icon == null && expanded == null
          ? const EdgeInsets.symmetric(horizontal: 15)
          : const EdgeInsets.only(left: 16, right: 10),
    );
  }
}

/// One row that scrolls sideways and keeps the selected chip visible.
/// [padding] is inside the scrolling area, so chips run to its edges.
class ZChips<T> extends StatefulWidget {
  const ZChips({
    required this.choices,
    required this.selected,
    required this.onChanged,
    this.leading,
    this.expanded,
    this.onDark = false,
    this.padding = EdgeInsets.zero,
    super.key,
  });
  final List<ZChoice<T>> choices;
  final T selected;
  final ValueChanged<T> onChanged;
  final Widget? leading;

  /// [ZChip.expanded] of the selected chip.
  final bool? expanded;
  final bool onDark;
  final EdgeInsets padding;

  @override
  State<ZChips<T>> createState() => _ZChipsState<T>();
}

class _ZChipsState<T> extends State<ZChips<T>> {
  final _scroll = ScrollController();
  final _keys = <T, GlobalKey>{};

  @override
  void initState() {
    super.initState();
    _revealAfterFrame(animate: false);
  }

  @override
  void didUpdateWidget(ZChips<T> old) {
    super.didUpdateWidget(old);
    // The arrow and a longer label can push the chip past the edge.
    if (old.selected != widget.selected || old.expanded != widget.expanded) {
      _revealAfterFrame(animate: true);
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _revealAfterFrame({required bool animate}) =>
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final chip = _keys[widget.selected]?.currentContext?.findRenderObject();
        if (chip == null) return;
        // A chip in full view stays where it is. One that is cut off goes to
        // the middle, so that the chips on both sides can be seen.
        final viewport = RenderAbstractViewport.of(chip);
        final position = _scroll.position;
        if (position.pixels <= viewport.getOffsetToReveal(chip, 0).offset &&
            position.pixels >= viewport.getOffsetToReveal(chip, 1).offset) {
          return;
        }
        // Scrolls this row alone, never the page around it.
        unawaited(
          position.ensureVisible(
            chip,
            alignment: 0.5,
            duration: animate && !ZMotion.calm(context)
                ? ZMotion.page
                : Duration.zero,
            curve: Curves.easeOut,
          ),
        );
      });

  @override
  Widget build(BuildContext context) => ClipRect(
    clipper: const _RowClip(),
    child: SingleChildScrollView(
      controller: _scroll,
      scrollDirection: Axis.horizontal,
      clipBehavior: Clip.none,
      padding: widget.padding,
      child: Row(
        spacing: widget.onDark ? 8 : 6,
        children: [
          ?widget.leading,
          for (final choice in widget.choices)
            ZChip(
              choice.label,
              key: _keys.putIfAbsent(choice.value, GlobalKey.new),
              selected: choice.value == widget.selected,
              expanded: choice.value == widget.selected
                  ? widget.expanded
                  : null,
              onDark: widget.onDark,
              onPressed: () => widget.onChanged(choice.value),
            ),
        ],
      ),
    ),
  );
}

/// Cuts a scrolling row at its sides only, so the focus ring stays whole.
class _RowClip extends CustomClipper<Rect> {
  const _RowClip();

  @override
  Rect getClip(Size size) => Rect.fromLTRB(0, -5, size.width, size.height + 5);

  @override
  bool shouldReclip(_RowClip old) => false;
}

/// The shape of a segment or chip.
class _Pill extends StatelessWidget {
  const _Pill({
    required this.label,
    required this.selected,
    required this.onDark,
    required this.onTap,
    required this.fill,
    required this.color,
    required this.padding,
    this.icon,
    this.expanded,
  });
  final String label;
  final bool? selected;
  final bool? expanded;
  final bool onDark;
  final VoidCallback onTap;
  final Color? fill;
  final Color color;
  final EdgeInsets padding;
  final ZIcon? icon;

  @override
  Widget build(BuildContext context) => ZTap(
    label: label,
    selected: selected,
    expanded: expanded,
    onTap: onTap,
    corner: 22,
    onDark: onDark,
    child: Container(
      constraints: const BoxConstraints(
        minHeight: ZSize.touch,
        minWidth: ZSize.touch,
      ),
      padding: padding,
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(22),
      ),
      child: Center(
        widthFactor: 1,
        heightFactor: 1,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                label,
                textAlign: TextAlign.center,
                style: ZText.smallStrong.copyWith(color: color),
              ),
            ),
            if (expanded != null) const SizedBox(width: 4),
            if (icon case final icon?)
              AnimatedRotation(
                turns: expanded ?? false ? 0.5 : 0,
                duration: ZMotion.calm(context) ? Duration.zero : ZMotion.fold,
                child: ZGlyph(icon, size: 18, color: color),
              ),
          ],
        ),
      ),
    ),
  );
}

/// 52 by 32. The row it sits in toggles it too.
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
  Widget build(BuildContext context) {
    final z = context.z;
    final duration = ZMotion.calm(context) ? Duration.zero : ZMotion.press;
    return ZTap(
      label: label,
      toggled: value,
      onTap: () => onChanged(!value),
      corner: 16,
      child: SizedBox(
        width: 52,
        height: ZSize.touch,
        child: Center(
          child: AnimatedContainer(
            duration: duration,
            width: 52,
            height: 32,
            padding: const EdgeInsets.all(2),
            decoration: ShapeDecoration(
              color: value ? z.selected : z.switchOff,
              shape: const StadiumBorder(),
            ),
            child: AnimatedAlign(
              duration: duration,
              alignment: value ? Alignment.centerRight : Alignment.centerLeft,
              child: AnimatedContainer(
                duration: duration,
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: value ? z.onSelected : z.paper,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: z.shadow.withValues(alpha: 0.3),
                      offset: const Offset(0, 1),
                      blurRadius: 4,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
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
          color: selected ? context.z.ink : context.z.switchOff,
          width: selected ? 7 : 2,
        ),
      ),
    ),
  );
}
