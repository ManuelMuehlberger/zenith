import 'package:flutter/services.dart';
import 'package:zenith/services/health_bridge.dart';

/// A health app in memory, which behaves as the real ones do.
class FakeHealth implements HealthBridge {
  FakeHealth() : _log = [], _ids = [0];

  /// The health app of another phone with the same one, as Apple Health is on
  /// two iPhones of a person.
  FakeHealth.sharedWith(FakeHealth other)
    : _log = other._log,
      _ids = other._ids;

  var available = true;
  HealthAccess allowed = (read: true, write: true);
  var broken = false;

  /// What happened, oldest first: a weight or the id of a deleted one.
  final List<Object> _log;

  /// The number of the next id.
  final List<int> _ids;
  final written = <List<HealthWeight>>[];
  final tokens = <String?>[];

  @override
  String get name => 'Apple Health';

  String scale(DateTime time, double kg, {String? id}) {
    final own = id ?? 'H${_ids[0]++}';
    _log.add((id: own, kg: kg, time: time, ownId: null));
    return own;
  }

  /// The same weights are in this health app too.
  void copyFrom(FakeHealth other) => _log.addAll(other._log);

  void delete(String id) => _log.add(id);

  /// Shows the first [count] entries no longer, without a word.
  void hide(int count) => _log.removeRange(0, count);

  /// The weights that are there now.
  Map<String, HealthWeight> get weights => {
    for (final entry in _log)
      if (entry case final HealthWeight weight)
        if (!_log.skip(_log.lastIndexOf(entry)).contains(weight.id))
          weight.ownId ?? weight.id: weight,
  };

  @override
  Future<bool> isAvailable() async => available;

  @override
  Future<HealthAccess> ask() async => access();

  @override
  Future<HealthAccess> access() async {
    if (broken) throw PlatformException(code: 'health');
    return allowed;
  }

  @override
  Future<HealthChanges> changes(String? token) async {
    tokens.add(token);
    final fresh = _log.skip(int.parse(token ?? '0')).toList();
    return (
      weights: [
        for (final entry in fresh)
          if (entry case final HealthWeight weight)
            if (!_log.skip(_log.lastIndexOf(entry)).contains(weight.id)) weight,
      ],
      gone: token == null ? const <String>[] : [...fresh.whereType<String>()],
      token: '${_log.length}',
      isAll: token == null,
    );
  }

  @override
  Future<void> write(List<HealthWeight> entries) async {
    written.add(entries);
    for (final entry in entries) {
      _log.add((
        id: 'H${_ids[0]++}',
        kg: entry.kg,
        time: entry.time,
        ownId: entry.ownId,
      ));
    }
  }

  @override
  Future<bool> openSettings() async => true;
}
