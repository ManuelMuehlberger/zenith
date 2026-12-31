import '../database_safety.dart';
import 'place.dart';
import 'safety_copies.dart';
import 'sync_engine.dart';
import 'sync_secrets.dart';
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
    if (await SyncStore.exists(await _around.database())) return SyncStatus.on;
    return await _secrets.login() == null
        ? SyncStatus.off
        : SyncStatus.replaced;
  }

  /// All data stays. The secrets go first: if the app is closed in between, a
  /// person can turn it off again, but nothing is sent any more.
  Future<void> turnOff(SyncEngine? engine) async {
    await engine?.close();
    await _secrets.forget();
    await (await _around.database()).transaction(SyncStore.drop);
  }

  /// Where the copy of the data from before the phone joined is, or null.
  Future<String?> get safetyCopy async {
    final db = await _around.database();
    if (!await SyncStore.exists(db)) return null;
    final name = (await SyncStore.readValues(db))[SyncValue.safetyCopy];
    if (name == null) return null;
    final copies = SafetyCopies(DatabaseFiles(db.path));
    return (await copies.list()).contains(name) ? copies.pathOf(name) : null;
  }

  /// Everything on this phone is as it was before it joined, and the sync is
  /// off. What was done here since is only in the place, so it is sent first.
  /// If that fails it throws a [NotSent], unless it may be lost. Also throws a
  /// [NoSafetyCopy], or what [goBackTo] throws. Then nothing has changed.
  Future<void> undoJoin(SyncEngine engine, {bool mayLose = false}) async {
    final copy = await safetyCopy;
    if (copy == null) throw const NoSafetyCopy();
    if (!mayLose && !await _isSent(engine)) throw const NotSent();
    await engine.close();
    await goBackTo(copy);
    await _secrets.forget();
  }

  Future<bool> _isSent(SyncEngine engine) async {
    try {
      final report = await engine.run(isByHand: true);
      if (report.outcome != SyncOutcome.done) return false;
    } on PlaceError {
      return false;
    }
    final values = await SyncStore.readValues(await _around.database());
    return !values.containsKey(SyncValue.unsent);
  }
}
