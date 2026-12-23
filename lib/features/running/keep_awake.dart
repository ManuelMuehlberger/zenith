import 'dart:async';

import 'package:logging/logging.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

Future<void> _switchLock(bool on) => WakelockPlus.toggle(enable: on);

/// Below this the screen is left alone: the running workout is built there
/// but not opened yet.
class AllowSleep extends InheritedWidget {
  const AllowSleep({required super.child, super.key});

  @override
  bool updateShouldNotify(AllowSleep oldWidget) => false;
}

/// Keeps the screen on while [child] is shown, except below [AllowSleep].
class KeepAwake extends StatefulWidget {
  const KeepAwake({
    required this.child,
    this.switchLock = _switchLock,
    super.key,
  });
  final Widget child;
  final Future<void> Function(bool on) switchLock;

  @override
  State<KeepAwake> createState() => _KeepAwakeState();
}

class _KeepAwakeState extends State<KeepAwake> with WidgetsBindingObserver {
  final _logger = Logger('KeepAwake');

  var _on = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  /// Also called when a built page moves out of [AllowSleep].
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final on = context.dependOnInheritedWidgetOfExactType<AllowSleep>() == null;
    if (on == _on) return;
    _on = on;
    unawaited(_switch(on));
  }

  /// The system may have taken the lock back in the meantime.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _on) unawaited(_switch(true));
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (_on) unawaited(_switch(false));
    super.dispose();
  }

  /// A screen that goes dark must not stop a workout.
  Future<void> _switch(bool on) async {
    try {
      await widget.switchLock(on);
    } catch (error, stack) {
      _logger.warning('Could not keep the screen on: $on', error, stack);
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
