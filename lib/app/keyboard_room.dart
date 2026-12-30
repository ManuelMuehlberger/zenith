import 'package:flutter/widgets.dart';

/// Gives the pages the room below the keyboard only while it is theirs.
///
/// Android can report the keyboard of another app when Zenith comes back from
/// the list of open apps, and never report that it went. Every page would then
/// end where that keyboard began. So the keyboard counts from the moment a text
/// field is in use until it is gone.
class KeyboardRoom extends StatefulWidget {
  const KeyboardRoom({required this.child, super.key});
  final Widget child;

  @override
  State<KeyboardRoom> createState() => _KeyboardRoomState();
}

class _KeyboardRoomState extends State<KeyboardRoom>
    with WidgetsBindingObserver {
  /// The keyboard that is reported was opened here.
  var _ours = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    FocusManager.instance.addListener(_look);
  }

  @override
  void dispose() {
    FocusManager.instance.removeListener(_look);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  static bool get _typing {
    final context = FocusManager.instance.primaryFocus?.context;
    return context != null &&
        (context.widget is EditableText ||
            context.findAncestorWidgetOfExactType<EditableText>() != null);
  }

  void _look() => _set(_ours || _typing);

  void _set(bool ours) {
    if (mounted && ours != _ours) setState(() => _ours = ours);
  }

  /// Back from another app, what was typed here before says nothing.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _set(_typing);
  }

  @override
  void didChangeMetrics() {
    if (mounted && View.of(context).viewInsets.bottom == 0) _set(_typing);
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    if (_ours || media.viewInsets.bottom == 0) return _with(media);
    return _with(
      media.copyWith(
        viewInsets: media.viewInsets.copyWith(bottom: 0),
        // The keyboard had taken this away.
        padding: media.padding.copyWith(bottom: media.viewPadding.bottom),
      ),
    );
  }

  Widget _with(MediaQueryData data) =>
      MediaQuery(data: data, child: widget.child);
}
