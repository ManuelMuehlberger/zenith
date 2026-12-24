import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Holds the page, and over all of it what a [CloseLayerPortal] below opens.
///
/// It is no [OverlayPortal]: screen readers would lose what that shows together
/// with the page it has to hide.
class CloseLayerHost extends StatefulWidget {
  const CloseLayerHost({required this.child, super.key});
  final Widget child;

  @override
  State<CloseLayerHost> createState() => _CloseLayerHostState();
}

class _CloseLayerHostState extends State<CloseLayerHost> {
  /// The portal that is open.
  _CloseLayerPortalState? _open;
  final _changed = ValueNotifier(0);

  /// Takes what [portal] shows now, after the frame that built it.
  void _take(_CloseLayerPortalState portal) =>
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final open = portal.mounted && portal.widget.open;
        if (!open && _open != portal) return;
        _open = open ? portal : null;
        _changed.value++;
      });

  @override
  void dispose() {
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
          builder: (context, _, _) => switch (_open) {
            final portal? when portal.mounted => Material(
              type: MaterialType.transparency,
              child: CloseLayer(
                onClose: portal.widget.onClose,
                child: portal.widget.builder(context),
              ),
            ),
            _ => const SizedBox.shrink(),
          },
        ),
      ],
    ),
  );
}

class _Host extends InheritedWidget {
  const _Host({required this.state, required super.child});
  final _CloseLayerHostState state;

  @override
  bool updateShouldNotify(_Host old) => state != old.state;
}

/// Opens what [builder] gives, a [Positioned], over the page of the
/// [CloseLayerHost] above, while [open]. Without a host nothing shows.
class CloseLayerPortal extends StatefulWidget {
  const CloseLayerPortal({
    required this.open,
    required this.onClose,
    required this.builder,
    required this.child,
    super.key,
  });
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
class CloseLayer extends StatefulWidget {
  const CloseLayer({required this.onClose, required this.child, super.key});
  final VoidCallback onClose;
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
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CallbackShortcuts(
    bindings: {
      const SingleActivator(LogicalKeyboardKey.escape): widget.onClose,
    },
    child: FocusScope(
      node: _focus,
      child: Stack(
        children: [
          Positioned.fill(child: _Barrier(onClose: widget.onClose)),
          widget.child,
        ],
      ),
    ),
  );
}

/// It does not darken the page, so that the value stays readable. Screen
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
