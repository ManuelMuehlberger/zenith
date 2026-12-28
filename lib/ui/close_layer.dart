import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/zenith_tokens.dart';

/// Darkens the page behind what a [CloseLayerPortal] opens, in the colour of
/// the other sheets. [lit] stays as bright as it is.
// policy: allow-public-api the layer over a page
class CloseLayerDim {
  const CloseLayerDim({
    required this.lit,
    required this.corners,
    required this.moves,
  });
  final GlobalKey lit;
  final BorderRadius corners;

  /// Notifies when [lit] moves or changes its size.
  final Listenable moves;
}

/// Holds the page, and over all of it what a [CloseLayerPortal] below opens.
///
/// It is no [OverlayPortal]: screen readers would lose what that shows together
/// with the page it has to hide.
// policy: allow-public-api the layer over a page
class CloseLayerHost extends StatefulWidget {
  const CloseLayerHost({required this.child, super.key});
  final Widget child;

  @override
  State<CloseLayerHost> createState() => _CloseLayerHostState();
}

class _CloseLayerHostState extends State<CloseLayerHost>
    with SingleTickerProviderStateMixin {
  /// The portal that is open.
  _CloseLayerPortalState? _open;
  final _changed = ValueNotifier(0);

  /// How far what has a [CloseLayerDim] is there, from 0 to 1.
  late final _way = AnimationController(vsync: this)..addStatusListener(_gone);
  late final _shown = CurvedAnimation(
    parent: _way,
    curve: Curves.easeOut,
    reverseCurve: Curves.easeIn,
  );

  /// What is shown, also while it leaves.
  Widget? _child;
  CloseLayerDim? _dim;
  VoidCallback _onClose = () {};

  /// Takes what [portal] shows now, after the frame that built it.
  void _take(_CloseLayerPortalState portal) =>
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final open = portal.mounted && portal.widget.open;
        if (!open && _open != portal) return;
        final calm = ZMotion.calm(context);
        _way.duration = _way.reverseDuration = calm
            ? Duration.zero
            : ZMotion.sheet;
        if (open) {
          final opens = _open == null;
          _open = portal;
          _dim = portal.widget.dim;
          _onClose = portal.widget.onClose;
          if (_dim == null) {
            _way.value = 1;
          } else if (opens) {
            _way.forward();
          }
        } else {
          _open = null;
          // What left the tree has nothing more to show.
          if (_dim == null || calm || !portal.mounted) {
            _way.value = 0;
            _child = null;
          } else {
            _way.reverse();
          }
        }
        _changed.value++;
      });

  void _gone(AnimationStatus status) {
    if (status != AnimationStatus.dismissed || _open != null) return;
    _child = null;
    _changed.value++;
  }

  @override
  void dispose() {
    _shown.dispose();
    _way.dispose();
    _changed.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _Host(
    state: this,
    child: Stack(
      fit: StackFit.expand,
      children: [
        widget.child,
        ValueListenableBuilder(
          valueListenable: _changed,
          builder: (context, _, _) {
            if (_open case final portal? when portal.mounted) {
              _child = portal.widget.builder(context);
            }
            final child = _child;
            if (child == null) return const SizedBox.shrink();
            return Material(
              type: MaterialType.transparency,
              child: CloseLayerShown(
                animation: _shown,
                child: CloseLayer(
                  onClose: _onClose,
                  leaving: _open == null,
                  backdrop: switch (_dim) {
                    final dim? => _Backdrop(dim: dim, shown: _shown),
                    null => null,
                  },
                  child: child,
                ),
              ),
            );
          },
        ),
      ],
    ),
  );
}

/// How far the layer above is there, for what slides in and out with it.
// policy: allow-public-api the layer over a page
class CloseLayerShown extends InheritedWidget {
  const CloseLayerShown({
    required this.animation,
    required super.child,
    super.key,
  });
  final Animation<double> animation;

  /// Complete where there is no layer.
  static Animation<double> of(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<CloseLayerShown>()
          ?.animation ??
      kAlwaysCompleteAnimation;

  @override
  bool updateShouldNotify(CloseLayerShown old) => animation != old.animation;
}

/// Calls something once the sheet around it has come in, so that a drawing does
/// not move while the sheet does. Without a sheet that is at once.
// policy: allow-public-api shared by the weight pickers
class ArrivalWait {
  Animation<double>? _animation;
  VoidCallback? _then;

  void start(BuildContext context, VoidCallback then) {
    stop();
    final layer = CloseLayerShown.of(context);
    final way = layer.isCompleted
        ? ModalRoute.of(context)?.animation ?? layer
        : layer;
    if (way.isCompleted) return then();
    _then = then;
    _animation = way..addStatusListener(_arrived);
  }

  void _arrived(AnimationStatus status) {
    if (!status.isCompleted) return;
    final then = _then;
    stop();
    then?.call();
  }

  void stop() {
    _animation?.removeStatusListener(_arrived);
    _animation = _then = null;
  }
}

/// The darkening, with a hole where [CloseLayerDim.lit] lies.
class _Backdrop extends StatelessWidget {
  const _Backdrop({required this.dim, required this.shown});
  final CloseLayerDim dim;
  final Animation<double> shown;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: CustomPaint(
      painter: BackdropPainter(
        color: context.z.backdrop,
        dim: dim,
        shown: shown,
        context: context,
      ),
    ),
  );
}

/// Reads where the lit part lies while painting, after the page was laid out,
/// so that the hole is never a frame behind.
@visibleForTesting
// policy: allow-public-api the layer over a page
class BackdropPainter extends CustomPainter {
  BackdropPainter({
    required this.color,
    required this.dim,
    required this.shown,
    required this.context,
  }) : super(repaint: Listenable.merge([shown, dim.moves]));
  final Color color;
  final CloseLayerDim dim;
  final Animation<double> shown;
  final BuildContext context;

  /// The hole, in the coordinates of this layer.
  Path? hole() {
    final lit = dim.lit.currentContext?.findRenderObject();
    final own = context.findRenderObject();
    if (lit is! RenderBox || !lit.hasSize || own is! RenderBox) return null;
    final origin = own.localToGlobal(Offset.zero);
    final toOwn = Matrix4.translationValues(-origin.dx, -origin.dy, 0)
      ..multiply(lit.getTransformTo(null));
    return (Path()..addRRect(dim.corners.toRRect(Offset.zero & lit.size)))
        .transform(toOwn.storage);
  }

  @override
  void paint(Canvas canvas, Size size) {
    // The hole counts twice and stays free. Cutting it out would take longer.
    final path = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(Offset.zero & size);
    if (hole() case final hole?) path.addPath(hole, Offset.zero);
    canvas.drawPath(
      path,
      Paint()..color = color.withValues(alpha: color.a * shown.value),
    );
  }

  /// The page was built again, which may have moved the lit part.
  @override
  bool shouldRepaint(BackdropPainter old) => true;
}

class _Host extends InheritedWidget {
  const _Host({required this.state, required super.child});
  final _CloseLayerHostState state;

  @override
  bool updateShouldNotify(_Host old) => state != old.state;
}

/// Opens what [builder] gives, a [Positioned], over the page of the
/// [CloseLayerHost] above, while [open]. Without a host nothing shows.
// policy: allow-public-api the layer over a page
class CloseLayerPortal extends StatefulWidget {
  const CloseLayerPortal({
    required this.open,
    required this.onClose,
    required this.builder,
    required this.child,
    this.dim,
    super.key,
  });

  /// Darkens the page. What is opened then also fades in and out.
  final CloseLayerDim? dim;
  final bool open;
  final VoidCallback onClose;
  final WidgetBuilder builder;
  final Widget child;

  @override
  State<CloseLayerPortal> createState() => _CloseLayerPortalState();
}

class _CloseLayerPortalState extends State<CloseLayerPortal> {
  _CloseLayerHostState? _host;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _host = context.dependOnInheritedWidgetOfExactType<_Host>()?.state;
    _host?._take(this);
  }

  @override
  void didUpdateWidget(CloseLayerPortal old) {
    super.didUpdateWidget(old);
    _host?._take(this);
  }

  @override
  void dispose() {
    _host?._take(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// [child], a [Positioned], and under it a barrier over everything else. A touch
/// beside [child] only closes it, and so does Escape.
// policy: allow-public-api the layer over a page
class CloseLayer extends StatefulWidget {
  const CloseLayer({
    required this.onClose,
    required this.child,
    this.backdrop,
    this.leaving = false,
    super.key,
  });
  final VoidCallback onClose;

  /// Drawn under the barrier.
  final Widget? backdrop;

  /// It was closed and is on its way out: nothing of it can be used.
  final bool leaving;
  final Widget child;

  @override
  State<CloseLayer> createState() => _CloseLayerState();
}

class _CloseLayerState extends State<CloseLayer> {
  final _focus = FocusScopeNode(debugLabel: 'CloseLayer');

  @override
  void initState() {
    super.initState();
    // Escape has to reach it, wherever the focus was.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focus.requestFocus();
    });
  }

  @override
  void didUpdateWidget(CloseLayer old) {
    super.didUpdateWidget(old);
    // Opened again before it was gone.
    if (old.leaving && !widget.leaving) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _focus.requestFocus();
      });
    }
  }

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    ignoring: widget.leaving,
    child: ExcludeSemantics(
      excluding: widget.leaving,
      child: ExcludeFocus(
        excluding: widget.leaving,
        child: CallbackShortcuts(
          bindings: {
            const SingleActivator(LogicalKeyboardKey.escape): widget.onClose,
          },
          child: FocusScope(
            node: _focus,
            child: Stack(
              children: [
                Positioned.fill(child: widget.backdrop ?? const SizedBox()),
                Positioned.fill(child: _Barrier(onClose: widget.onClose)),
                widget.child,
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

/// Takes every touch beside what is open. It draws nothing. Screen
/// readers get it as a button, and nothing of what lies below.
class _Barrier extends StatelessWidget {
  const _Barrier({required this.onClose});
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) => BlockSemantics(
    child: Semantics(
      container: true,
      button: true,
      label: 'Close',
      onTap: onClose,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onTap: onClose,
        // Not a pan: that needs a longer way than the pull that puts the whole
        // page away, which would take the drag.
        onVerticalDragStart: (_) => onClose(),
        onHorizontalDragStart: (_) => onClose(),
      ),
    ),
  );
}
