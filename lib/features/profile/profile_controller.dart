import 'package:flutter/foundation.dart';

import '../../domain/profile.dart';
import '../../domain/stores.dart';

/// One setting that was changed.
typedef ProfileChange = Profile Function(Profile profile);

/// The last write of each store, so that a second visit of the page queues up
/// behind the first.
final _writes = Expando<Future<void>>();

/// The profile as the page shows it. A change is shown at once and written in
/// the order it was made. Writes go on when the page is left.
class ProfileController extends ChangeNotifier {
  ProfileController(this.store, {required this.onWriteFailed}) {
    store.addListener(_notify);
  }

  final ProfileStore store;
  final VoidCallback onWriteFailed;

  /// Changes the store does not have yet, oldest first.
  final _pending = <ProfileChange>[];
  var _disposed = false;
  var _failures = 0;

  /// Grows with every failed write, for a field that has to take its text back.
  int get failures => _failures;

  Profile get profile => _pending.fold(
    store.profile ?? const Profile(name: ''),
    (shown, change) => change(shown),
  );

  void apply(ProfileChange change) {
    _pending.add(change);
    _notify();
    _writes[store] = (_writes[store] ?? Future<void>.value()).then(
      (_) => _write(change),
    );
  }

  Future<void> _write(ProfileChange change) async {
    var failed = false;
    try {
      // On top of what is stored by now, so that a failed change stays out.
      if (store.profile case final stored?) await store.save(change(stored));
    } catch (_) {
      failed = true;
    }
    _pending.removeAt(0);
    if (failed) {
      _failures++;
      onWriteFailed();
    }
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    store.removeListener(_notify);
    super.dispose();
  }
}
