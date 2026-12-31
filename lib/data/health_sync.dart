import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:logging/logging.dart';

import '../domain/stores.dart';
import '../models/user_data.dart';
import '../services/health_bridge.dart';
import '../services/sync/synced_weights.dart';
import 'health_memory.dart';
import 'profile_store.dart';
import 'serial_queue.dart';

/// Keeps the body weight the same in Zenith and in the health app.
///
/// Weights of other apps are kept beside the own entries, under the id they
/// have there, so that a change or deletion finds them again. Own entries are
/// written under their own id: the health app replaces them by it, and one that
/// comes back is recognised.
// policy: allow-public-api the HealthStore of the real app.
class HealthSync extends ChangeNotifier implements HealthStore {
  HealthSync({
    required this.profile,
    this.bridge = const HealthBridgeService(),
    this.now = DateTime.now,
    this.syncedWeights,
  }) {
    profile
      ..addListener(_writeNew)
      ..onWeightsDeleted = _keepDeleted;
  }

  final StoredProfileStore profile;
  final HealthBridge bridge;
  final Clock now;

  /// What other phones did, or null while none sync.
  final Future<SyncedWeights?> Function()? syncedWeights;

  final _queue = SerialQueue();
  final _logger = Logger('HealthSync');
  HealthMemory? _memory;
  var _available = false;
  var _loaded = false;
  var _disposed = false;
  Future<void>? _waiting;
  HealthIssue? _issue;

  /// What a scale can mean. Everything else is a slip or not a person.
  static const _leastKg = 20.0;
  static const _mostKg = 300.0;

  /// A clock can be ahead by a time zone. Further on, it is wrong.
  static const _mostAhead = Duration(days: 1);

  @override
  String get name => bridge.name;

  @override
  bool get isAvailable => _available;

  @override
  bool get isOn => _memory != null;

  @override
  HealthIssue? get issue => _issue;

  @override
  int get ownWeights => _own.length;

  @override
  bool get hasRead =>
      profile.data?.weightHistory.any((entry) => entry.isFromHealth) ?? false;

  Iterable<WeightEntry> get _own =>
      profile.ownWeights.where((entry) => !entry.isMadeUp);

  /// Reads whether the sync is on, and begins one. Loading again means other
  /// data than before: a restored backup lacks what was read after it, so
  /// everything is read once more.
  Future<void> load() async {
    await _queue.run(() async {
      _available = await bridge.isAvailable();
      final memory = _available ? await HealthMemory.read() : null;
      if (_loaded && memory != null) {
        memory.token = null;
        await memory.save();
      }
      _loaded = true;
      _memory = memory;
      _tell();
    });
    unawaited(sync());
  }

  @override
  Future<bool> turnOn({required bool withOlder}) => _queue.run(() async {
    final HealthAccess access;
    try {
      access = await bridge.ask();
    } on Exception catch (error, stackTrace) {
      _failed(error, stackTrace);
      return false;
    }
    if (access.read == false && !access.write) {
      _issue = HealthIssue.refused;
      _tell();
      return false;
    }
    final memory = HealthMemory(
      since: now(),
      older: {
        if (withOlder)
          for (final entry in _own) entry.id,
      },
      // By name, as their moment can move past this one on a journey.
      written: {
        if (!withOlder)
          for (final entry in _own)
            entry.id: HealthMemory.clockOf(entry.timestamp),
      },
    );
    await memory.save();
    _memory = memory;
    _tell();
    unawaited(sync());
    return true;
  });

  @override
  Future<void> turnOff() => _queue.run(() async {
    await HealthMemory.erase();
    _memory = null;
    _issue = null;
    _tell();
  });

  @override
  Future<bool> openSettings() => bridge.openSettings();

  @override
  Future<void> sync() {
    if (_waiting case final waiting?) return waiting;
    // An idle queue starts at once, and then nothing waits.
    var started = false;
    final run = _queue.run(() {
      // From here on another call has something new to find.
      started = true;
      _waiting = null;
      return _run();
    });
    if (!started) _waiting = run;
    return run;
  }

  Future<void> _run({bool reads = true}) async {
    final memory = _memory;
    if (memory == null || profile.data == null) return;
    try {
      final (:read, :write) = await bridge.access();
      // So it is on a new phone too, which got this memory from the old one.
      if (read != true && !write && memory.seen.isNotEmpty) {
        memory.seen.clear();
        await memory.save();
      }
      final synced = await syncedWeights?.call();
      if (synced != null) await _learn(memory, synced);
      if (reads && read != false) await _read(memory);
      if (write) await _write(memory);
      _issue = switch ((read, write)) {
        (false, false) => HealthIssue.refused,
        (false, true) => HealthIssue.readRefused,
        (_, false) => HealthIssue.writeRefused,
        _ => null,
      };
    } on Exception catch (error, stackTrace) {
      _failed(error, stackTrace);
    }
    _tell();
  }

  /// A weight that was deleted on another phone must not come back from the
  /// health app of this one. And one that another phone wrote last is written to
  /// the health app by that phone: two phones can have the same one.
  Future<void> _learn(HealthMemory memory, SyncedWeights synced) async {
    final deleted = synced.deleted.difference(memory.deleted);
    final theirs = [
      for (final entry in _unwritten(memory))
        if (synced.ofOthers[entry.id] == entry.timestamp) entry,
    ];
    if (deleted.isEmpty && theirs.isEmpty) return;
    memory.deleted.addAll(deleted);
    for (final entry in theirs) {
      memory.written[entry.id] = HealthMemory.clockOf(entry.timestamp);
      memory.older.remove(entry.id);
    }
    await memory.save();
  }

  void _failed(Exception error, StackTrace stackTrace) {
    _logger.warning('The health app cannot be reached', error, stackTrace);
    _issue = HealthIssue.failed;
    _tell();
  }

  Future<void> _read(HealthMemory memory) async {
    final (:weights, :gone, :token, :isAll) = await bridge.changes(
      memory.token,
    );
    final history = profile.data!.weightHistory;
    final known = {for (final entry in history) entry.id};
    final latest = now().add(_mostAhead);
    bool deleted(String id) =>
        memory.deleted.contains(id) && !known.contains(id);
    final found = [
      for (final (:id, :kg, :time, :ownId) in weights)
        if (kg >= _leastKg && kg <= _mostKg && !time.isAfter(latest))
          if (ownId == null) ...[
            if (!deleted(WeightEntry.idFromHealth(id)))
              WeightEntry.fromHealth(id, timestamp: time, value: kg),
          ]
          // An own one that is missing here, as after a new installation.
          else if (!known.contains(ownId) && !deleted(ownId))
            WeightEntry(id: ownId, timestamp: time, value: kg),
    ];
    final removed = [
      ...gone.map(WeightEntry.idFromHealth),
      if (isAll) ..._missing(history, found, memory.seen),
    ];
    if (found.isNotEmpty || removed.isNotEmpty) {
      await profile.keepHealthWeights(found, gone: removed);
    }
    for (final entry in found) {
      if (entry.isFromHealth) {
        memory.seen.add(entry.id);
      } else {
        memory.written[entry.id] = HealthMemory.clockOf(entry.timestamp);
      }
    }
    // Only now, or a weight that could not be stored would never come again.
    memory.token = token;
    await memory.save();
  }

  /// The ids of [seen] entries that are not among [found], which is all there is.
  /// The phone may hide old weights or, without a word, all of them. So nothing
  /// from before the first one it shows counts as deleted.
  static Iterable<String> _missing(
    List<WeightEntry> history,
    List<WeightEntry> found,
    Set<String> seen,
  ) {
    final shown = found.where((entry) => entry.isFromHealth).toList();
    if (shown.isEmpty) return const [];
    final ids = {for (final entry in shown) entry.id};
    final first = shown
        .map((entry) => entry.timestamp)
        .reduce((a, b) => b.isBefore(a) ? b : a);
    return [
      for (final entry in history)
        if (seen.contains(entry.id) &&
            !ids.contains(entry.id) &&
            !entry.timestamp.isBefore(first))
          entry.id,
    ];
  }

  List<WeightEntry> _unwritten(HealthMemory memory) => [
    for (final entry in _own)
      if (!entry.timestamp.isBefore(memory.since) ||
          memory.older.contains(entry.id) ||
          // One from before that was changed since.
          memory.written.containsKey(entry.id))
        if (memory.written[entry.id] != HealthMemory.clockOf(entry.timestamp))
          entry,
  ];

  Future<void> _write(HealthMemory memory) async {
    final entries = _unwritten(memory);
    if (entries.isEmpty) return;
    await bridge.write([
      for (final entry in entries)
        (id: '', ownId: entry.id, kg: entry.value, time: entry.timestamp),
    ]);
    for (final entry in entries) {
      memory.written[entry.id] = HealthMemory.clockOf(entry.timestamp);
    }
    memory.older.clear();
    await memory.save();
  }

  /// Entries were deleted in Zenith.
  ///
  /// Not in the queue: a read in it waits for the profile, which waits for this.
  Future<void> _keepDeleted(Iterable<String> ids) async {
    final memory = _memory;
    if (memory == null) return;
    memory.deleted.addAll(ids);
    await memory.save();
  }

  /// A weight was entered.
  void _writeNew() {
    final memory = _memory;
    if (memory == null || _unwritten(memory).isEmpty) return;
    unawaited(_queue.run(() => _run(reads: false)));
  }

  void _tell() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _memory = null;
    profile
      ..removeListener(_writeNew)
      ..onWeightsDeleted = null;
    super.dispose();
  }
}
