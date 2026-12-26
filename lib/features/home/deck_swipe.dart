import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../theme/zenith_tokens.dart';

/// Tells the card below how far it is from its place in the middle: 0 there, 1
/// one card further left, -1 one card further right. Always 0 with reduced
/// motion.
class DeckSwipe extends StatefulWidget {
  const DeckSwipe({
    required this.scroll,
    required this.stop,
    required this.stride,
    required this.child,
    super.key,
  });
  final ScrollController scroll;

  /// Where the deck is scrolled to with this card in its place. The first and
  /// the last one stand still at an end before that.
  final double stop;
  final double stride;
  final Widget child;

  static ValueListenable<double> of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_Swipe>()?.swipe ??
      const AlwaysStoppedAnimation(0);

  @override
  State<DeckSwipe> createState() => _DeckSwipeState();
}

class _DeckSwipeState extends State<DeckSwipe> {
  final _swipe = ValueNotifier<double>(0);
  var _calm = false;

  @override
  void initState() {
    super.initState();
    widget.scroll.addListener(_update);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _calm = ZMotion.calm(context);
    _afterLayout();
  }

  @override
  void didUpdateWidget(DeckSwipe old) {
    super.didUpdateWidget(old);
    if (old.scroll != widget.scroll) {
      old.scroll.removeListener(_update);
      widget.scroll.addListener(_update);
    }
    _afterLayout();
  }

  /// The place is known once the deck has its size.
  void _afterLayout() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (mounted) _update();
  });

  void _update() {
    if (_calm || !widget.scroll.hasClients) {
      _swipe.value = 0;
      return;
    }
    final position = widget.scroll.position;
    if (!position.hasContentDimensions) return;
    final stop = widget.stop.clamp(
      position.minScrollExtent,
      position.maxScrollExtent,
    );
    _swipe.value = ((position.pixels - stop) / widget.stride).clamp(-1.0, 1.0);
  }

  @override
  void dispose() {
    widget.scroll.removeListener(_update);
    _swipe.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      _Swipe(swipe: _swipe, child: widget.child);
}

class _Swipe extends InheritedWidget {
  const _Swipe({required this.swipe, required super.child});
  final ValueListenable<double> swipe;

  @override
  bool updateShouldNotify(_Swipe old) => old.swipe != swipe;
}
