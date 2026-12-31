import 'package:material_ui/material_ui.dart';

import '../domain/stores.dart';
import 'app_scope.dart';

/// A page on which data of other phones may appear: nothing on it would write
/// over them. Not while a page or a sheet is above it, or somebody types.
class QuietPlace extends StatefulWidget {
  const QuietPlace({required this.child, super.key});
  final Widget child;

  @override
  State<QuietPlace> createState() => _QuietPlaceState();
}

class _QuietPlaceState extends State<QuietPlace> {
  AutoBackupStore? _store;
  ModalRoute<Object?>? _route;
  var _wasOnTop = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final store = AppScope.of(context).autoBackup;
    if (store != _store) {
      _store?.removeQuietPlace(_isQuiet);
      _store = store?..addQuietPlace(_isQuiet);
    }
    // Comes again when a page above is closed.
    _route = ModalRoute.of(context);
    if (_isOnTop && !_wasOnTop) store?.becameQuiet();
    _wasOnTop = _isOnTop;
  }

  /// As it is now, and not at the last frame.
  bool get _isOnTop => _route?.isCurrent ?? true;

  bool _isQuiet() {
    final focused = FocusManager.instance.primaryFocus?.context;
    return _isOnTop &&
        focused?.findAncestorStateOfType<EditableTextState>() == null;
  }

  @override
  void dispose() {
    _store?.removeQuietPlace(_isQuiet);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
