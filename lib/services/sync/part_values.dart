import 'dart:convert';

import '../merge/merge_rows.dart';
import 'canonical.dart';
import 'part_key.dart';
import 'sync_schema.dart';

const _alive = 'true';

/// The columns of [row] that differ from what is usual. Nothing stored counts
/// as the usual.
// policy: allow-public-api how rows become parts.
Map<String, Object?> written(Row row, Columns columns) => {
  for (final MapEntry(key: column, value: usual) in columns.entries)
    if (row[column] case final value? when !_same(value, usual)) column: value,
};

/// The columns of a stored value with the usual for all that it leaves out.
// policy: allow-public-api how parts become rows.
Row filled(Map<String, Object?>? value, Columns columns) => {
  for (final MapEntry(key: column, value: usual) in columns.entries)
    column: value?[column] ?? usual,
};

bool _same(Object? a, Object? b) => a == b || (a is num && b is num && a == b);

/// The columns that a part of kind [kind] called [name] has, or null if this
/// version of the app does not know it.
// policy: allow-public-api the columns that a part holds.
Columns? columnsOf(String kind, String name) {
  for (final table in rootTables) {
    if (table.kind == kind) return table.parts[name];
  }
  return null;
}

SingleTable? _single(String kind) {
  for (final table in singleTables) {
    if (table.kind == kind) return table;
  }
  return null;
}

/// What this version of the app understands of a stored value, or null if that
/// is nothing.
// policy: allow-public-api what can be shown of a part.
String? knownOf(String key, String? value) {
  if (value == null) return null;
  final words = key.split('/');
  final decoded = jsonDecode(value);
  switch (words.first) {
    case orderKind || bundledKind:
      return value;
    case entryKind:
      return canonical(_entry(decoded as Map<String, Object?>));
    case final kind when _single(kind) != null:
      return canonical(_only(decoded, _single(kind)!.columns));
  }
  if (words.length != 3) return null;
  if (words.last == lifePart) return value == _alive ? value : null;
  if (words.last == awardsPart && words.first == workoutTable.kind) {
    return canonical([
      for (final award in decoded as List<Object?>) _child(award, awardColumns),
    ]);
  }
  final columns = columnsOf(words.first, words.last);
  if (columns == null) return null;
  final known = _only(decoded, columns);
  return known.isEmpty ? null : canonical(known);
}

Map<String, Object?> _only(Object? value, Columns columns) =>
    written(value! as Map<String, Object?>, columns);

Map<String, Object?> _child(Object? value, Columns columns) => {
  'id': (value! as Map<String, Object?>)['id'],
  ..._only(value, columns),
};

Map<String, Object?> _entry(Map<String, Object?> value) => {
  'in': value['in'],
  ..._only(value, entryColumns),
  'sets': [
    for (final set in value['sets']! as List<Object?>) _child(set, setColumns),
  ],
};

/// [value], written by this version of the app, with all that a newer one had
/// put into [before]. Null if nothing is in it.
// policy: allow-public-api keeps what an older app does not know.
String? withUnknown(String key, String? value, String? before) {
  if (before == null) return value;
  final old = jsonDecode(before);
  final now = value == null ? null : jsonDecode(value);
  final words = key.split('/');
  if (words.first == entryKind) {
    if (now == null) return null;
    return canonical(_withUnknownEntry(now, old));
  }
  if (old is List && now is List && words.last == awardsPart) {
    return canonical(_withUnknownRows(now, old, awardColumns));
  }
  final columns = words.length == 3
      ? columnsOf(words.first, words.last)
      : _single(words.first)?.columns;
  if (columns == null || old is! Map<String, Object?>) return value;
  final joined = {..._unknown(old, columns), ...?now as Map<String, Object?>?};
  return joined.isEmpty && value == null ? null : canonical(joined);
}

Map<String, Object?> _unknown(
  Map<String, Object?> value,
  Columns columns, [
  Set<String> others = const {},
]) => {
  for (final MapEntry(:key, value: field) in value.entries)
    if (!columns.containsKey(key) && !others.contains(key)) key: field,
};

Map<String, Object?> _withUnknownEntry(Object? now, Object? old) {
  final value = now! as Map<String, Object?>;
  final before = old! as Map<String, Object?>;
  return {
    ..._unknown(before, entryColumns, {'in', 'sets'}),
    ...value,
    'sets': _withUnknownRows(value['sets'], before['sets'], setColumns),
  };
}

/// Rows are the same if their id is.
List<Object?> _withUnknownRows(Object? now, Object? old, Columns columns) {
  final before = {
    for (final row in (old! as List<Object?>).cast<Map<String, Object?>>())
      row['id']: row,
  };
  return [
    for (final row in (now! as List<Object?>).cast<Map<String, Object?>>())
      {
        ..._unknown(before[row['id']] ?? const {}, columns, {'id'}),
        ...row,
      },
  ];
}

/// Throws a [FormatException] if a part from another phone would make rows that
/// the app cannot read. Parts it does not know are fine.
// policy: allow-public-api nothing gets into the book without it.
void checkPart(String key, Object? value) {
  final words = key.split('/');
  if (words.length < 2 || words.any((word) => word.isEmpty) && !_isList(key)) {
    throw FormatException('Not a key: $key');
  }
  if (value == null) return;
  final kind = words.first;
  if (kind == orderKind) {
    _check(value is List && value.every((id) => id is String), key);
  } else if (kind == entryKind) {
    _checkEntry(key, value);
  } else if (kind == switchTable.kind) {
    _check(words.length == 5 && value is Map, key);
    _checkTime(wordsOf(key)[2], key);
  } else if (kind == bundledKind) {
    _checkColumns(key, value, bundledColumns);
  } else if (_single(kind) case final table?) {
    _check(words.length == table.id.length + 1, key);
    _checkColumns(key, value, table.columns);
    if (kind == weightTable.kind) _checkTime((value as Map)['timestamp'], key);
  } else if (words.length == 3) {
    _checkRootPart(key, value);
  }
}

/// The plans without a folder have no name for their list.
bool _isList(String key) => key == orderKey(plansList(null));

void _check(bool isRight, String key) {
  if (!isRight) throw FormatException('Not a part: $key');
}

void _checkRootPart(String key, Object value) {
  final [kind, _, name] = key.split('/');
  if (name == lifePart) return _check(value == true, key);
  if (name == awardsPart && kind == workoutTable.kind) {
    return _checkRows(key, value, awardColumns);
  }
  final columns = columnsOf(kind, name);
  if (columns != null) _checkColumns(key, value, columns);
}

void _checkEntry(String key, Object value) {
  _check(value is Map<String, Object?>, key);
  final entry = value as Map<String, Object?>;
  final owner = entry['in'];
  _check(
    owner is String &&
        owner.split('/').length == 2 &&
        {planTable.kind, workoutTable.kind}.contains(kindOf(owner)),
    key,
  );
  _checkColumns(key, value, entryColumns);
  _checkRows(key, entry['sets'], setColumns);
}

void _checkRows(String key, Object? value, Columns columns) {
  _check(value is List, key);
  final ids = <Object?>{};
  for (final row in value! as List<Object?>) {
    _check(row is Map<String, Object?> && row['id'] is String, key);
    _check(ids.add((row! as Map)['id']), key);
    _checkColumns(key, row, columns);
  }
}

void _checkColumns(String key, Object? value, Columns columns) {
  _check(value is Map<String, Object?>, key);
  final row = value! as Map<String, Object?>;
  for (final column in columns.keys) {
    final field = row[column];
    if (field == null) continue;
    if (wholeColumns.contains(column)) {
      _check(field is int, key);
    } else if (realColumns.contains(column)) {
      _check(field is num, key);
    } else {
      _check(field is String, key);
      if (timeColumns.contains(column)) _checkTime(field, key);
    }
  }
}

void _checkTime(Object? value, String key) =>
    _check(value is String && DateTime.tryParse(value) != null, key);
