import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../app/zenith_app.dart';
import '../domain/stores.dart';
import 'debug_page.dart';
import 'sample_stores.dart';

/// The new app on sample data. Holding two fingers on the screen opens the
/// debug page.
// policy: allow-public-api part of the sample app.
class DebugApp extends StatefulWidget {
  const DebugApp({super.key, this.now});

  /// The time of the sample data. Without it the time runs.
  final Clock? now;

  /// How long the two fingers have to stay.
  static const hold = Duration(milliseconds: 600);

  @override
  State<DebugApp> createState() => _DebugAppState();
}

class _DebugAppState extends State<DebugApp> {
  var _variant = SampleVariant.full;
  late AppStores _stores = SampleStores(now: widget.now);
  var _navigator = GlobalKey<NavigatorState>();
  final _fingers = <int>{};
  Timer? _timer;
  var _open = false;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _down(PointerDownEvent event) {
    _fingers.add(event.pointer);
    if (_fingers.length == 2) _timer = Timer(DebugApp.hold, _openDebugPage);
  }

  void _up(PointerEvent event) {
    _fingers.remove(event.pointer);
    _timer?.cancel();
  }

  Future<void> _openDebugPage() async {
    if (_open) return;
    _open = true;
    await _navigator.currentState!.push(
      MaterialPageRoute<void>(
        builder: (_) => DebugPage(variant: _variant, onVariant: _show),
      ),
    );
    _open = false;
  }

  /// Starts the app again with fresh data.
  void _show(SampleVariant variant) => setState(() {
    _variant = variant;
    _stores = SampleStores(variant: variant, now: widget.now);
    _navigator = GlobalKey<NavigatorState>();
    _open = false;
  });

  @override
  Widget build(BuildContext context) {
    // The first frame of an iPhone can come before the window has a size.
    if (MediaQuery.sizeOf(context).isEmpty) return const SizedBox.shrink();
    return Listener(
      onPointerDown: _down,
      onPointerUp: _up,
      onPointerCancel: _up,
      child: ZenithApp(
        // A new key drops all pages and the state of the tabs.
        key: ObjectKey(_stores),
        stores: _stores,
        navigatorKey: _navigator,
      ),
    );
  }
}
