import 'dart:convert';

import '../merge/merge_rows.dart';
import 'canonical.dart';
import 'part_key.dart';
import 'part_values.dart';
import 'sync_schema.dart';

/// What is in the tables of the app, as parts.
// policy: allow-public-api what is compared with the book.
final class PhoneParts {
  PhoneParts._(this.rows);

  /// Reads the rows of [syncedTables].
  factory PhoneParts.of(Rows rows) => PhoneParts._(rows)
    .._readRoots()
    .._readSingles()
    .._readEntries()
    .._readAwards()
    .._readBundled();

  final Rows rows;

  /// Canonical text by key.
  final parts = <String, String>{};

  /// The ids of every list with rows, as the app lists them.
  final orders = <String, List<String>>{};

  /// Workouts that are not finished. The sync does not touch their rows.
  final leftAlone = <String>{};

  /// The rows of finished workouts and plans, by the key of their part.
  final entries = <String, Row>{};
  final sets = <String, List<Row>>{};
  final _owners = <String, String>{};
  final _byOwner = <String, List<String>>{};

  /// The workout or plan that an entry on the phone is in.
  String? ownerOf(String entry) => _owners[entry];

  /// The keys of all entries on the phone that are in [root].
  Iterable<String> entriesOf(String root) => _byOwner[root] ?? const [];

  /// The exercises of the app that something names.
  final bundled = <String, String>{};

  bool get hasProfile => rows[profileTable.table]!.isNotEmpty;

  bool isAlive(String root) => parts.containsKey(lifeOf(root));

  void _put(String key, Object? value) => parts[key] = canonical(value);

  void _readRoots() {
    for (final table in rootTables) {
      for (final row in rows[table.table]!) {
        if (table.kind == exerciseTable.kind && row['isCustom'] != 1) continue;
        final isProfile = table.kind == profileTable.kind;
        final root = partKey([
          table.kind,
          isProfile ? profileId : row[table.id]! as String,
        ]);
        if (table.kind == workoutTable.kind &&
            row['status'] != finishedStatus) {
          leftAlone.add(root);
          continue;
        }
        _put(lifeOf(root), true);
        for (final MapEntry(key: name, value: columns) in table.parts.entries) {
          final value = written(row, columns);
          if (value.isNotEmpty) _put('$root/$name', value);
        }
        // The app uses the first profile.
        if (isProfile) break;
      }
    }
    orders[foldersList] = _ids(
      _listed(rows[folderTable.table]!, thenByName: true),
    );
    final byFolder = grouped(rows[planTable.table]!, 'folderId');
    for (final MapEntry(key: folder, value: plans) in byFolder.entries) {
      orders[plansList(folder as String?)] = _ids(_listed(plans));
    }
  }

  void _readSingles() {
    for (final table in singleTables) {
      for (final row in rows[table.table]!) {
        final key = partKey([
          table.kind,
          for (final column in table.id) row[column]! as String,
        ]);
        _put(key, written(row, table.columns));
      }
    }
  }

  void _readEntries() {
    final setsOf = grouped(rows['WorkoutSet']!, 'workoutExerciseId');
    final byOwner = <String, List<Row>>{};
    for (final row in rows['WorkoutExercise']!) {
      final owner = _ownerOf(row);
      if (!isAlive(owner)) continue;
      (byOwner[owner] ??= []).add(row);
    }
    for (final MapEntry(key: owner, value: rows) in byOwner.entries) {
      final listed = _listed(rows);
      orders[entriesList(owner)] = _ids(listed);
      for (final row in listed) {
        final key = partKey([entryKind, row['id']! as String]);
        final own = _listed(setsOf[row['id']] ?? const [], by: 'setIndex');
        entries[key] = row;
        _owners[key] = owner;
        (_byOwner[owner] ??= []).add(key);
        sets[key] = own;
        _put(key, {
          'in': owner,
          ...written(row, entryColumns),
          'sets': [
            for (final set in own)
              {'id': set['id'], ...written(set, setColumns)},
          ],
        });
      }
    }
  }

  static String _ownerOf(Row entry) => switch (entry['workoutId']) {
    final String id => partKey([workoutTable.kind, id]),
    _ => partKey([planTable.kind, '${entry['workoutTemplateId']}']),
  };

  void _readAwards() {
    final awards = grouped(rows['WorkoutAchievement']!, 'workoutId');
    for (final MapEntry(key: workout, value: rows) in awards.entries) {
      final root = partKey([workoutTable.kind, workout! as String]);
      if (!isAlive(root)) continue;
      final ids = _ids(rows)..sort();
      final byId = {for (final row in rows) row['id']: row};
      _put('$root/$awardsPart', [
        for (final id in ids) {'id': id, ...written(byId[id]!, awardColumns)},
      ]);
    }
  }

  void _readBundled() {
    final used = {
      for (final row in entries.values) row['exerciseSlug'],
      for (final row in rows[switchTable.table]!) ...[
        row['fromSlug'],
        row['toSlug'],
      ],
    };
    for (final row in rows[exerciseTable.table]!) {
      if (row['isCustom'] == 1 || !used.contains(row['slug'])) continue;
      final key = partKey([bundledKind, row['slug']! as String]);
      bundled[key] = canonical(written(row, bundledColumns));
    }
  }

  static List<String> _ids(List<Row> rows) => [
    for (final row in rows) row['id']! as String,
  ];

  /// The rows as the app lists them. Rows without a place come first, and those
  /// with the same place stay as they are stored.
  static List<Row> _listed(
    List<Row> rows, {
    String by = 'orderIndex',
    bool thenByName = false,
  }) {
    final places = {for (final (index, row) in rows.indexed) row: index};
    int compare(Row a, Row b) {
      final byPlace = _place(a[by]).compareTo(_place(b[by]));
      if (byPlace != 0) return byPlace;
      final byName = thenByName
          ? textOf(a['name']).compareTo(textOf(b['name']))
          : 0;
      return byName != 0 ? byName : places[a]!.compareTo(places[b]!);
    }

    return [...rows]..sort(compare);
  }

  static num _place(Object? value) =>
      value is num ? value : double.negativeInfinity;

  // policy: allow-public-api names are compared as SQLite does.
  static String textOf(Object? value) => '${value ?? ''}'.toLowerCase();
}

/// [ids] in the order of [list], and what is not in it at the end. That end is
/// the same on every phone.
// policy: allow-public-api the one way a list is put in order.
List<String> arranged(List<String> list, List<String> ids) {
  final left = {...ids};
  return [
    for (final id in list)
      if (left.remove(id)) id,
    ...left.toList()..sort(),
  ];
}

// policy: allow-public-api the ids that the part of an order holds.
List<String> idsOf(String order) => (jsonDecode(order) as List).cast<String>();
