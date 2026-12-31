import 'dart:convert';

import '../merge/merge_rows.dart';
import 'canonical.dart';
import 'part.dart';
import 'part_key.dart';
import 'part_values.dart';
import 'phone_parts.dart';
import 'sync_schema.dart';

/// What the tables of the phone should hold according to the book: the same
/// parts that [PhoneParts] reads from them afterwards.
// policy: allow-public-api what is shown, and what it is checked against.
final class ShowTarget {
  ShowTarget(this.book, this.phone) {
    _findRoots();
    _findSingles();
    _findEntries();
    _findOrders();
  }

  final Book book;
  final PhoneParts phone;

  /// Canonical text by key.
  final parts = <String, String>{};

  /// The ids of every list with rows, in their order.
  final orders = <String, List<String>>{};

  /// The exercises of the app that are named and not on this phone.
  final missingBundled = <String, String>{};

  bool isAlive(String root) => parts.containsKey(lifeOf(root));

  /// What this version understands of a part. Reading it again is only needed
  /// where the phone has something else.
  String? _known(String key, Part part) =>
      part.value == phone.parts[key] ? part.value : knownOf(key, part.value);

  void _findRoots() {
    final kinds = {for (final table in rootTables) table.kind};
    for (final MapEntry(:key, value: part) in book.entries) {
      if (part.isGone || !kinds.contains(kindOf(key))) continue;
      final root = rootOf(key);
      if (phone.leftAlone.contains(root)) continue;
      if (book[lifeOf(root)]?.value == null) continue;
      if (_known(key, part) case final value?) parts[key] = value;
    }
    // A plan whose folder was removed elsewhere has none.
    parts.removeWhere(
      (key, value) =>
          key.startsWith('${planTable.kind}/') &&
          key.endsWith('/place') &&
          !_hasFolder(_folderOf(value)),
    );
  }

  static String? _folderOf(String? place) => place == null
      ? null
      : (jsonDecode(place) as Map<String, Object?>)['folderId'] as String?;

  bool _hasFolder(String? id) =>
      id != null && !(book[partKey([folderTable.kind, id])]?.isGone ?? true);

  void _findSingles() {
    final kinds = {for (final table in singleTables) table.kind};
    for (final MapEntry(:key, value: part) in book.entries) {
      final kind = kindOf(key);
      if (part.isGone) continue;
      if (kinds.contains(kind)) {
        parts[key] = _known(key, part)!;
      } else if (kind == bundledKind) {
        missingBundled[key] = part.value!;
      }
    }
    final here = {
      for (final row in phone.rows[exerciseTable.table]!)
        partKey([bundledKind, row['slug']! as String]),
    };
    missingBundled.removeWhere((key, _) => here.contains(key));
  }

  void _findEntries() {
    final keys = [
      for (final MapEntry(:key, value: part) in book.entries)
        if (kindOf(key) == entryKind && !part.isGone) key,
    ]..sort();
    final taken = _setsOfLeftAlone();
    for (final key in keys) {
      final value = _known(key, book[key]!)!;
      if (value == phone.parts[key]) {
        if (!isAlive(_ownerOnPhone(key))) continue;
        parts[key] = _isFree(phone.sets[key]!, taken)
            ? value
            : _withFreeSets(value, taken);
        continue;
      }
      final owner = (jsonDecode(value) as Map<String, Object?>)['in'];
      if (isAlive(owner! as String)) parts[key] = _withFreeSets(value, taken);
    }
  }

  String _ownerOnPhone(String key) {
    final row = phone.entries[key]!;
    return row['workoutId'] == null
        ? partKey([planTable.kind, row['workoutTemplateId']! as String])
        : partKey([workoutTable.kind, row['workoutId']! as String]);
  }

  Set<Object?> _setsOfLeftAlone() {
    final entries = {
      for (final row in phone.rows['WorkoutExercise']!)
        if (row['workoutId'] case final String id
            when phone.leftAlone.contains(partKey([workoutTable.kind, id])))
          row['id'],
    };
    return {
      for (final row in phone.rows['WorkoutSet']!)
        if (entries.contains(row['workoutExerciseId'])) row['id'],
    };
  }

  /// Takes the ids of [sets] unless one is taken.
  static bool _isFree(List<Row> sets, Set<Object?> taken) {
    final ids = {for (final set in sets) set['id']};
    if (ids.any(taken.contains)) return false;
    taken.addAll(ids);
    return true;
  }

  /// A set can be in two exercises, if two phones changed them. It gets another
  /// id in the second one, the same on every phone.
  static String _withFreeSets(String value, Set<Object?> taken) {
    final entry = jsonDecode(value) as Map<String, Object?>;
    return canonical({
      ...entry,
      'sets': [
        for (final set in entry['sets']! as List<Object?>)
          {
            ...set! as Map<String, Object?>,
            'id': _freeId((set as Map)['id'] as String, taken),
          },
      ],
    });
  }

  static String _freeId(String id, Set<Object?> taken) {
    var free = id;
    while (!taken.add(free)) {
      free = otherId(free);
    }
    return free;
  }

  void _findOrders() {
    final lists = <String, List<String>>{};
    void add(String list, String id) => (lists[list] ??= []).add(id);
    for (final MapEntry(:key, :value) in parts.entries) {
      final kind = kindOf(key);
      if (kind == folderTable.kind) {
        add(foldersList, wordsOf(key)[1]);
      } else if (kind == planTable.kind && key.endsWith('/$lifePart')) {
        final place = parts['${rootOf(key)}/place'];
        add(plansList(_folderOf(place)), wordsOf(key)[1]);
      } else if (kind == entryKind) {
        final owner = value == phone.parts[key]
            ? _ownerOnPhone(key)
            : (jsonDecode(value) as Map<String, Object?>)['in']! as String;
        add(entriesList(owner), wordsOf(key)[1]);
      }
    }
    for (final MapEntry(key: list, value: ids) in lists.entries) {
      final order = book[orderKey(list)]?.value;
      orders[list] = arranged(order == null ? const [] : idsOf(order), ids);
    }
  }
}
