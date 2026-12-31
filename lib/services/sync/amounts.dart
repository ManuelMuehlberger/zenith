import 'dart:convert';

import '../merge/merge_rows.dart';
import 'part_key.dart';
import 'phone_parts.dart';
import 'sync_schema.dart';

/// How much is in a thing, as a few counts. For a workout that are its done
/// sets and each kind of value they hold, for a plan its exercises and sets.
// policy: allow-public-api what the brake compares.
typedef Amount = List<int>;

/// Something that has less than before. [after] is null if it is gone.
// policy: allow-public-api what the brake counts.
typedef Drop = ({Amount before, Amount? after});

/// Whether so much of a thing is gone that it counts like a deleted one. A
/// workout may lose up to half, as a person corrects one. A plan is lost once it
/// has no exercise, or none of its sets.
// policy: allow-public-api what the brake counts.
bool isLost(String key, Amount before, Amount? after) {
  if (after == null) return true;
  final isWorkout = kindOf(key) == workoutTable.kind;
  for (final (index, count) in before.indexed) {
    final left = index < after.length ? after[index] : 0;
    if (isWorkout ? left * 2 < count : left == 0 && count > 0) return true;
  }
  return false;
}

/// Compares what is in the workouts, plans, weights and own exercises of two
/// states, of which one is that of the phone.
// policy: allow-public-api what the brake looks at.
final class Amounts {
  Amounts({
    required PhoneParts phone,
    required this.other,
    required this.isPhoneLater,
  }) : _phone = phone {
    _findChangedEntries();
    _findDrops();
  }

  final PhoneParts _phone;

  /// The parts of the other state.
  final Map<String, String> other;
  final bool isPhoneLater;

  /// What has less in the later state, by the row it is in.
  final drops = <String, Drop>{};

  /// The entries that differ, as the other state has them. Reading all of them
  /// would take long.
  final _changed = <String>{};
  final _others = <String, List<(String, Row)>>{};
  final _roots = <String>{};

  Map<String, String> get _earlier => isPhoneLater ? other : _phone.parts;
  Map<String, String> get _later => isPhoneLater ? _phone.parts : other;

  static bool _isCounted(String key) =>
      kindOf(key) == weightTable.kind ||
      key.endsWith('/$lifePart') && kindOf(key) != profileTable.kind;

  static String _thingOf(String key) =>
      kindOf(key) == weightTable.kind ? key : rootOf(key);

  bool _isThere(String thing, Map<String, String> parts) => parts.containsKey(
    kindOf(thing) == weightTable.kind ? thing : lifeOf(thing),
  );

  void _findChangedEntries() {
    for (final key in {...other.keys, ..._phone.parts.keys}) {
      if (kindOf(key) != entryKind) continue;
      final value = other[key];
      if (value == _phone.parts[key]) continue;
      _changed.add(key);
      if (_phone.ownerOf(key) case final owner?) _roots.add(owner);
      if (value == null) continue;
      final entry = jsonDecode(value) as Row;
      final owner = entry['in']! as String;
      _roots.add(owner);
      (_others[owner] ??= []).add((key, entry));
    }
  }

  void _findDrops() {
    for (final key in _earlier.keys) {
      if (_isCounted(key) && !_later.containsKey(key)) _add(_thingOf(key));
    }
    _roots.forEach(_add);
  }

  void _add(String thing) {
    // A workout that runs again is not gone.
    if (_phone.leftAlone.contains(thing) || !_isThere(thing, _earlier)) return;
    final before = _count(thing, isOfPhone: !isPhoneLater);
    final after = amountNow(thing);
    final isLess =
        after == null ||
        before.indexed.any((count) => after[count.$1] < count.$2);
    if (isLess) drops[thing] = (before: before, after: after);
  }

  /// What is in [thing] in the later state, or null if it is gone.
  Amount? amountNow(String thing) =>
      _isThere(thing, _later) ? _count(thing, isOfPhone: isPhoneLater) : null;

  Amount _count(String thing, {required bool isOfPhone}) {
    final isWorkout = kindOf(thing) == workoutTable.kind;
    if (!isWorkout && kindOf(thing) != planTable.kind) return const [1];
    var entries = 0;
    final sets = <Row>[];
    for (final key in _phone.entriesOf(thing)) {
      if (!isOfPhone && _changed.contains(key)) continue;
      entries++;
      sets.addAll(_phone.sets[key]!);
    }
    if (!isOfPhone) {
      for (final (_, entry) in _others[thing] ?? const <(String, Row)>[]) {
        entries++;
        sets.addAll((entry['sets']! as List).cast<Row>());
      }
    }
    if (!isWorkout) return [entries, sets.length];
    int having(String column) => sets.where((set) {
      final value = set[column];
      return value is num && value != 0;
    }).length;
    return [for (final column in _doneColumns) having(column)];
  }

  static const _doneColumns = [
    'isCompleted',
    'actualReps',
    'actualWeight',
    'actualDurationSeconds',
    'actualDifficulty',
  ];
}
