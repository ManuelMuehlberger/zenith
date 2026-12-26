import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../domain/stores.dart';

/// Rebuilds [builder] each time a whole second has passed since [anchor], and
/// nothing around it.
// policy: allow-public-api for clocks that show seconds.
class SecondTicker extends StatefulWidget {
  const SecondTicker({
    required this.anchor,
    required this.now,
    required this.builder,
    this.running = true,
    super.key,
  });
  final DateTime anchor;
  final Clock now;
  final WidgetBuilder builder;

  /// False while a clock is paused.
  final bool running;

  @override
  State<SecondTicker> createState() => _SecondTickerState();
}

class _SecondTickerState extends State<SecondTicker> {
  static const _second = Duration(seconds: 1);
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _schedule();
  }

  @override
  void didUpdateWidget(SecondTicker old) {
    super.didUpdateWidget(old);
    if (old.anchor != widget.anchor || old.running != widget.running) {
      _schedule();
    }
  }

  void _schedule() {
    _timer?.cancel();
    if (!widget.running) return;
    final passed = widget.now().difference(widget.anchor).inMicroseconds;
    final left = _second.inMicroseconds - passed % _second.inMicroseconds;
    _timer = Timer(Duration(microseconds: left), () {
      setState(() {});
      _schedule();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context);
}
