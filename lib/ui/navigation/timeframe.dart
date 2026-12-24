part of '../navigation.dart';

/// The circle in the header that opens to the left. Open, it lies over the page
/// and hides the header title beside it. A choice, a tap anywhere else and the
/// back gesture close it.
class ZTimeframeButton extends StatefulWidget {
  const ZTimeframeButton({
    required this.value,
    required this.onChanged,
    this.choices = Timeframe.values,
    super.key,
  });

  /// What can be chosen.
  final List<Timeframe> choices;
  final Timeframe value;
  final ValueChanged<Timeframe> onChanged;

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
            boxShadow: ZShadows.header,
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
    // Wider for large text, as far as the screen allows.
    final scale = MediaQuery.textScalerOf(context).scale(100) / 100;
    final openWidth = math.min(
      widget.choices.fold(0.0, (sum, frame) => sum + _columns[frame]!) *
          math.max(1.0, scale),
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
        Positioned(
          left: 0,
          // Reaches under the round end of the choices.
          width: math.max(0, button.right - width + ZSize.headerButton / 2),
          top: button.top - 10,
          height: ZSize.header,
          child: IgnorePointer(
            child: Opacity(
              opacity: choices,
              child: ColoredBox(color: context.z.page),
            ),
          ),
        ),
        Positioned(
          top: button.top,
          left: button.right - width,
          width: width,
          child: _pill(context, openWidth, choices, circle),
        ),
      ],
    );
  }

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
      borderRadius: BorderRadius.circular(ZSize.headerButton / 2),
      boxShadow: ZShadows.header,
    ),
    child: Stack(
      children: [
        // Keeps its full width and is uncovered from the right.
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          reverse: true,
          physics: const NeverScrollableScrollPhysics(),
          child: IgnorePointer(
            ignoring: !_open,
            child: Opacity(
              opacity: choices,
              child: SizedBox(width: openWidth, child: _choices(context)),
            ),
          ),
        ),
        if (circle > 0)
          Positioned(
            top: 0,
            bottom: 0,
            right: 0,
            width: ZSize.headerButton,
            child: IgnorePointer(
              child: ExcludeSemantics(
                child: Opacity(opacity: circle, child: _short(context)),
              ),
            ),
          ),
      ],
    ),
  );

  Widget _choices(BuildContext context) => Semantics(
    container: true,
    explicitChildNodes: true,
    label: 'Timeframe',
    child: IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final frame in widget.choices)
            Expanded(flex: _columns[frame]!, child: _choice(context, frame)),
        ],
      ),
    ),
  );

  Widget _choice(BuildContext context, Timeframe frame) {
    final z = context.z;
    final selected = frame == widget.value;
    return Semantics(
      container: true,
      button: true,
      selected: selected,
      inMutuallyExclusiveGroup: true,
      label: frame.label,
      onTap: () => _choose(frame),
      excludeSemantics: true,
      child: ZPress.custom(
        onTap: () => _choose(frame),
        builder: (focused) => CustomPaint(
          // Inside, because the white pill cuts off what is outside.
          foregroundPainter: focused
              ? ZFocusRing(
                  selected ? z.accent : z.ink,
                  ZSize.headerButton / 2,
                  inside: true,
                )
              : null,
          child: Container(
            constraints: const BoxConstraints(minHeight: ZSize.headerButton),
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: selected ? z.selected : null,
              borderRadius: BorderRadius.circular(ZSize.headerButton / 2),
            ),
            child: Text(
              frame.label,
              textAlign: TextAlign.center,
              style: ZText.smallStrong.copyWith(
                color: selected ? z.onSelected : z.ink,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
