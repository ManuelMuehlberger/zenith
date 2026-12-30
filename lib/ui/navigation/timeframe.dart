part of '../navigation.dart';

/// The circle in the header that opens to the left. Open, it lies over the page
/// and hides the header title beside it. A choice, a tap anywhere else and the
/// back gesture close it. A [compact] one stands on a card: it opens into a
/// square of short choices, two by two, and hides no title.
class ZTimeframeButton extends StatefulWidget {
  const ZTimeframeButton({
    required this.value,
    required this.onChanged,
    this.choices = Timeframe.values,
    this.untrained = const {},
    this.compact = false,
    super.key,
  });

  /// What can be chosen.
  final List<Timeframe> choices;
  final Timeframe value;
  final ValueChanged<Timeframe> onChanged;

  /// Choices without a workout, grey and not to be chosen.
  final Set<Timeframe> untrained;
  final bool compact;

  static const _gap = 4.0;

  /// The circle of a compact choice, which grows with the text as far as the
  /// closed circle's.
  static double _cell(BuildContext context) =>
      ZSize.headerButton * textScaleOf(context).clamp(1.0, 1.3);

  /// The width and height of an open [compact] one with four choices, so that
  /// a card can leave it room.
  static double compactSide(BuildContext context) =>
      2 * _cell(context) + 3 * _gap;

  @override
  State<ZTimeframeButton> createState() => _ZTimeframeButtonState();
}

class _ZTimeframeButtonState extends State<ZTimeframeButton>
    with SingleTickerProviderStateMixin {
  static const _duration = Duration(milliseconds: 320);
  static const _overshoot = Cubic(.3, 1.25, .5, 1);

  /// How long the circle's text and the three choices take to fade, as parts
  /// of [_duration].
  static const _circleFade = 150 / 320;
  static const _choiceFade = 200 / 320;

  /// The width of each choice, open.
  static const _columns = {
    Timeframe.days7: 74,
    Timeframe.weeks4: 82,
    Timeframe.months6: 92,
    Timeframe.all: 56,
  };

  final _portal = OverlayPortalController();
  late final _motion = AnimationController(vsync: this, duration: _duration);
  late final _grow = CurvedAnimation(
    parent: _motion,
    curve: _overshoot,
    reverseCurve: _overshoot.flipped,
  );
  var _open = false;

  @override
  void initState() {
    super.initState();
    _motion.addStatusListener((status) {
      if (status == AnimationStatus.dismissed && !_open) _hide();
    });
  }

  @override
  void dispose() {
    _grow.dispose();
    _motion.dispose();
    super.dispose();
  }

  void _hide() {
    if (_portal.isShowing) setState(_portal.hide);
  }

  void _setOpen(bool open) {
    if (open == _open) return;
    setState(() {
      _open = open;
      if (open) _portal.show();
    });
    if (!ZMotion.calm(context)) {
      unawaited(open ? _motion.forward() : _motion.reverse());
      return;
    }
    _motion.value = open ? 1 : 0;
    if (!open) _hide();
  }

  void _choose(Timeframe frame) {
    _setOpen(false);
    widget.onChanged(frame);
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_open,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) _setOpen(false);
    },
    child: OverlayPortal.overlayChildLayoutBuilder(
      controller: _portal,
      overlayChildBuilder: _overlay,
      child: Visibility(
        visible: !_portal.isShowing,
        maintainSize: true,
        maintainAnimation: true,
        maintainState: true,
        child: _circle(context),
      ),
    ),
  );

  Widget _circle(BuildContext context) => Semantics(
    container: true,
    button: true,
    expanded: false,
    label: 'Timeframe, now ${widget.value.label}. Change it',
    onTap: () => _setOpen(true),
    excludeSemantics: true,
    child: ZPress.custom(
      onTap: () => _setOpen(true),
      builder: (focused) => CustomPaint(
        foregroundPainter: focused
            ? ZFocusRing(context.z.ink, ZSize.headerButton / 2)
            : null,
        child: Container(
          width: ZSize.headerButton,
          height: ZSize.headerButton,
          decoration: BoxDecoration(
            color: context.z.card,
            shape: BoxShape.circle,
            boxShadow: context.art.shadows.header,
          ),
          child: _short(context),
        ),
      ),
    ),
  );

  Widget _short(BuildContext context) => Center(
    child: Text(
      widget.value.short,
      softWrap: false,
      textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3),
      style: ZText.smallStrong.copyWith(
        color: context.z.ink,
        fontVariations: const [FontVariation('wght', 750)],
      ),
    ),
  );

  Widget _overlay(BuildContext context, OverlayChildLayoutInfo info) {
    final button = MatrixUtils.transformRect(
      info.childPaintTransform,
      Offset.zero & info.childSize,
    );
    final openWidth = widget.compact
        ? ZTimeframeButton.compactSide(context)
        // Wider for large text, as far as the screen allows.
        : math.min(
            widget.choices.fold(0.0, (sum, frame) => sum + _columns[frame]!) *
                math.max(1.0, textScaleOf(context)),
            button.right - ZSize.margin,
          );
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): () => _setOpen(false),
      },
      child: FocusScope(
        autofocus: true,
        child: AnimatedBuilder(
          animation: _motion,
          builder: (context, _) => _layers(context, button, openWidth),
        ),
      ),
    );
  }

  Widget _layers(BuildContext context, Rect button, double openWidth) {
    final width = math.max(
      ZSize.headerButton,
      lerpDouble(ZSize.headerButton, openWidth, _grow.value)!,
    );
    // Both fades count from the start of the current direction.
    final closing = !_open;
    final passed = closing ? 1 - _motion.value : _motion.value;
    final gone = (passed / _circleFade).clamp(0.0, 1.0);
    final come = (passed / _choiceFade).clamp(0.0, 1.0);
    final choices = closing ? 1 - come : come;
    final circle = closing ? gone : 1 - gone;
    return Stack(
      children: [
        if (_open) Positioned.fill(child: _barrier()),
        // The header title would show beside the open choices.
        if (!widget.compact) _veil(context, button, width, choices),
        Positioned(
          top: button.top,
          left: button.right - width,
          width: width,
          // The square grows downwards as it grows to the left.
          height: widget.compact
              ? math.max(
                  ZSize.headerButton,
                  lerpDouble(ZSize.headerButton, openWidth, _grow.value)!,
                )
              : null,
          child: _pill(context, openWidth, choices, circle),
        ),
      ],
    );
  }

  Widget _veil(
    BuildContext context,
    Rect button,
    double width,
    double opacity,
  ) => Positioned(
    left: 0,
    // Reaches under the round end of the choices.
    width: math.max(0, button.right - width + ZSize.headerButton / 2),
    top: button.top - 10,
    height: ZSize.header,
    child: IgnorePointer(
      child: Opacity(
        opacity: opacity,
        child: ColoredBox(color: context.z.page),
      ),
    ),
  );

  Widget _barrier() => BlockSemantics(
    child: Semantics(
      container: true,
      button: true,
      label: 'Close the timeframe',
      onTap: () => _setOpen(false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onTap: () => _setOpen(false),
        onPanStart: (_) => _setOpen(false),
      ),
    ),
  );

  Widget _pill(
    BuildContext context,
    double openWidth,
    double choices,
    double circle,
  ) => Container(
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      color: context.z.card,
      borderRadius: BorderRadius.circular(_corner(context)),
      boxShadow: context.art.shadows.header,
    ),
    child: Stack(
      children: [
        // Keeps its full size and is uncovered from the top right.
        _uncovered(
          openWidth,
          IgnorePointer(
            ignoring: !_open,
            child: Opacity(opacity: choices, child: _choices(context)),
          ),
        ),
        if (circle > 0)
          Positioned(
            top: 0,
            bottom: widget.compact ? null : 0,
            right: 0,
            width: ZSize.headerButton,
            height: widget.compact ? ZSize.headerButton : null,
            child: IgnorePointer(
              child: ExcludeSemantics(
                child: Opacity(opacity: circle, child: _short(context)),
              ),
            ),
          ),
      ],
    ),
  );

  /// From the round end of the circle to that of the open shape.
  double _corner(BuildContext context) {
    const closed = ZSize.headerButton / 2;
    if (!widget.compact) return closed;
    final open = ZTimeframeButton._cell(context) / 2 + 5;
    return lerpDouble(closed, open, _motion.value)!;
  }

  Widget _uncovered(double openWidth, Widget child) => widget.compact
      ? Positioned.fill(
          child: OverflowBox(
            alignment: Alignment.topRight,
            minWidth: openWidth,
            maxWidth: openWidth,
            minHeight: openWidth,
            maxHeight: openWidth,
            child: child,
          ),
        )
      : SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          reverse: true,
          physics: const NeverScrollableScrollPhysics(),
          child: SizedBox(width: openWidth, child: child),
        );

  Widget _choices(BuildContext context) => Semantics(
    container: true,
    explicitChildNodes: true,
    label: 'Timeframe',
    child: widget.compact ? _square(context) : _row(context),
  );

  Widget _row(BuildContext context) => IntrinsicHeight(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final frame in widget.choices)
          Expanded(flex: _columns[frame]!, child: _choice(context, frame)),
      ],
    ),
  );

  /// Two by two.
  Widget _square(BuildContext context) => Padding(
    padding: const EdgeInsets.all(ZTimeframeButton._gap),
    child: Wrap(
      spacing: ZTimeframeButton._gap,
      runSpacing: ZTimeframeButton._gap,
      children: [
        for (final frame in widget.choices)
          SizedBox.square(
            dimension: ZTimeframeButton._cell(context),
            child: _choice(context, frame),
          ),
      ],
    ),
  );

  Widget _choice(BuildContext context, Timeframe frame) {
    final z = context.z;
    final selected = frame == widget.value;
    final off = widget.untrained.contains(frame);
    final choose = off ? null : () => _choose(frame);
    final color = selected
        ? z.onSelected
        : off
        ? z.inkSoft.withValues(alpha: 0.5)
        : z.ink;
    final text = Text(
      widget.compact ? frame.short : frame.label,
      textAlign: TextAlign.center,
      textScaler: widget.compact
          ? MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3)
          : null,
      style: ZText.smallStrong.copyWith(color: color),
    );
    final radius = widget.compact
        ? ZTimeframeButton._cell(context) / 2
        : ZSize.headerButton / 2;
    final shape = Container(
      constraints: const BoxConstraints(minHeight: ZSize.headerButton),
      padding: const EdgeInsets.all(4),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: selected ? z.selected : null,
        borderRadius: BorderRadius.circular(radius),
      ),
      child: text,
    );
    return Semantics(
      container: true,
      button: true,
      enabled: !off,
      selected: selected,
      inMutuallyExclusiveGroup: true,
      label: off ? '${frame.label}, nothing trained' : frame.label,
      onTap: choose,
      excludeSemantics: true,
      child: choose == null
          ? shape
          : ZPress.custom(
              onTap: choose,
              builder: (focused) => CustomPaint(
                // Inside, because the white pill cuts off what is outside.
                foregroundPainter: focused
                    ? ZFocusRing(
                        selected ? z.accent : z.ink,
                        radius,
                        inside: true,
                      )
                    : null,
                child: shape,
              ),
            ),
    );
  }
}
