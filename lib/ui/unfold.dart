import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../theme/zenith_tokens.dart';

/// Shows [child] below what is above it when it gets [open], and folds it away
/// again. Folded it is not there at all, also not for screen readers.
// policy: allow-public-api shared by cards that open in place
class ZUnfold extends StatefulWidget {
  const ZUnfold({required this.open, required this.child, super.key});
  final bool open;
  final Widget child;

  @override
  State<ZUnfold> createState() => _ZUnfoldState();
}

class _ZUnfoldState extends State<ZUnfold> with SingleTickerProviderStateMixin {
  late final _motion = AnimationController(
    vsync: this,
    duration: ZMotion.fold,
    value: widget.open ? 1 : 0,
  );
  late final _height = CurvedAnimation(
    parent: _motion,
    curve: Curves.easeOutCubic,
    reverseCurve: Curves.easeInCubic,
  );

  @override
  void didUpdateWidget(ZUnfold old) {
    super.didUpdateWidget(old);
    if (old.open == widget.open) return;
    if (ZMotion.calm(context)) {
      _motion.value = widget.open ? 1 : 0;
      return;
    }
    unawaited(widget.open ? _motion.forward() : _motion.reverse());
  }

  @override
  void dispose() {
    _height.dispose();
    _motion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _motion,
    builder: (context, child) => _motion.isDismissed
        ? const SizedBox(width: double.infinity)
        : ClipRect(
            child: SizeTransition(
              sizeFactor: _height,
              alignment: Alignment.topCenter,
              child: child,
            ),
          ),
    child: widget.child,
  );
}
