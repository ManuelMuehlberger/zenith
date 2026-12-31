import 'place.dart';
import 'safety_copies.dart';
import 'sync_engine.dart';
import 'sync_secrets.dart';
import 'sync_setup.dart';
import 'sync_store.dart';

// policy: allow-public-api what the page of the sync shows first.
enum SyncStatus {
  off,
  on,

  /// It was on, and then a backup was restored. The data in the place is as it
  /// was, and this phone has to join it again.
  replaced,
}

/// Something of this phone is nowhere else yet.
// policy: allow-public-api the page asks whether it may be lost.
final class NotSent implements Exception {
  const NotSent();
  @override
  String toString() => 'NotSent';
}

/// Turns the sync off, with or without going back to what the phone had before.
/// Neither touches a file in the place or any other phone.
// policy: allow-public-api what the page of the sync calls.
final class SyncSwitch {
  const SyncSwitch(this._around, this._secrets, {required this.goBackTo});

  final SyncSurroundings _around;
  final SyncSecrets _secrets;

  /// Replaces the database with the copy at a path.
  final Future<void> Function(String path) goBackTo;

  /// Throws a [SecretsUnavailable] only if the phone gives out no secrets while
  /// the sync is not on.
  Future<SyncStatus> get status async {
    final db = await _around.database();
    if (await SyncStore.turnedOffBook(db) != null) return SyncStatus.off;
    if (await SyncStore.exists(db)) return SyncStatus.on;
    return await _secrets.login() == null
        ? SyncStatus.off
        : SyncStatus.replaced;
  }

  /// All data stays, and what the sync knows of it, see [SyncSetup.goOn]. The
  /// secrets go first: if the app is closed in between, a person can turn it off
  /// again, but nothing is sent any more.
  Future<void> turnOff(SyncRunner? engine) async {
    await engine?.close();
    await _secrets.forget();
    await (await _around.database()).transaction((txn) async {
      if (!await SyncStore.exists(txn)) return;
      await SyncStore.write(txn, SyncValue.isOff, 1);
    });
  }

  /// Whether [forget] has something to remove.
  Future<bool> get remembers async =>
      await SyncStore.turnedOffBook(await _around.database()) != null;

  /// Removes all that the sync knows. Turning it on again is a first join then,
  /// and where both sides have something the place counts.
  Future<void> forget() async =>
      (await _around.database()).transaction(SyncStore.dropTurnedOff);

  /// Where the copy of the data from before the phone joined is, or null.
  Future<String?> get safetyCopy async {
    final db = await _around.database();
    if (!await SyncStore.exists(db)) return null;
    final name = (await SyncStore.readValues(db))[SyncValue.safetyCopy];
    if (name == null) return null;
    final copies = SafetyCopies.of(db.path);
    return (await copies.list()).contains(name) ? copies.pathOf(name) : null;
  }

  /// Everything on this phone is as it was before it joined, and the sync is
  /// off. What was done here since is only in the place, so it is sent first.
  /// If that fails, or the sync is off, it throws a [NotSent], unless it may be
  /// lost. Also throws a [NoSafetyCopy], or what [goBackTo] throws. Then nothing
  /// has changed.
  Future<void> undoJoin(SyncRunner? engine, {bool mayLose = false}) async {
    final copy = await safetyCopy;
    if (copy == null) throw const NoSafetyCopy();
    if (!mayLose && !await _isSent(engine)) throw const NotSent();
    await engine?.close();
    await goBackTo(copy);
    await _secrets.forget();
  }

  Future<bool> _isSent(SyncRunner? engine) async {
    if (engine == null) return false;
    try {
      final outcome = (await engine.run(isByHand: true)).outcome;
      // What still waits to be shown comes from the place.
      if (outcome != SyncOutcome.done && outcome != SyncOutcome.waitsToShow) {
        return false;
      }
    } on PlaceError {
      return false;
    }
    final values = await SyncStore.readValues(await _around.database());
    return !values.containsKey(SyncValue.unsent);
  }
}
