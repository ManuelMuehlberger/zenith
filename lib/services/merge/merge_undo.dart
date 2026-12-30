import 'merge_plan.dart';
import 'merge_rows.dart';

/// Which rows go when adding a backup is taken back, by table. Only rows that
/// [done] added, and only while they are as they were added: a workout, a
/// workout to start, an exercise or a body weight that was changed since stays
/// whole. So does what is used by something that stays.
// policy: allow-public-api the undo of adding a backup.
Map<String, Set<Object?>> rowsToTakeBack(MergePlan done, Rows now) =>
    _TakeBack(done, now).rows();

class _TakeBack {
  _TakeBack(this._done, this._now) {
    for (final MapEntry(key: table, value: column) in mergedTables.entries) {
      _here[table] = {for (final row in _of(table)) row[column]: row};
      _added[table] = [
        for (final added in _done.added)
          if (added.table == table) added.row,
      ];
    }
    for (final (:table, :column, parent: _) in _owned) {
      _children['$table.$column'] = (
        added: grouped(_added[table]!, column),
        now: grouped(_of(table), column),
      );
    }
  }

  final MergePlan _done;
  final Rows _now;
  final _here = <String, Map<Object?, Row>>{};
  final _added = <String, List<Row>>{};
  final _children =
      <
        String,
        ({Map<Object?, List<Row>> added, Map<Object?, List<Row>> now})
      >{};
  final _gone = {for (final table in mergedTables.keys) table: <Object?>{}};

  /// A plan is not part of its folder: moving it changes neither.
  static final _owned = [
    for (final link in parentColumns)
      if (link.parent != 'WorkoutFolder') link,
  ];

  /// What changes when other rows are moved, without this one being touched.
  static const _places = {
    'WorkoutTemplate': {'folderId', 'orderIndex'},
    'WorkoutFolder': {'orderIndex'},
  };

  List<Row> _of(String table) => _now[table] ?? const [];

  Map<String, Set<Object?>> rows() {
    _takeWorkouts();
    _takePlans();
    _takeExercises();
    for (final row in _added['WeightEntry']!) {
      if (_isIntact('WeightEntry', row)) _gone['WeightEntry']!.add(row['id']);
    }
    return _gone;
  }

  void _takeWorkouts() {
    for (final row in _added['Workout']!) {
      if (_isIntact('Workout', row)) _take('Workout', row['id']);
    }
    final workouts = _here['Workout']!;
    for (final row in _added['ExerciseSwitch']!) {
      final id = row['workoutId'];
      final stays = workouts.containsKey(id) && !_gone['Workout']!.contains(id);
      if (!stays && _isIntact('ExerciseSwitch', row)) {
        _gone['ExerciseSwitch']!.add(row['id']);
      }
    }
  }

  /// Once it is known which workouts stay.
  void _takePlans() {
    for (final row in _added['WorkoutTemplate']!) {
      final id = row['id'];
      if (_isIntact('WorkoutTemplate', row) &&
          !_isUsed('Workout', const ['templateId'], id)) {
        _take('WorkoutTemplate', id);
      }
    }
    for (final row in _added['WorkoutFolder']!) {
      if (_isIntact('WorkoutFolder', row) &&
          !_isUsed('WorkoutTemplate', const ['folderId'], row['id'])) {
        _gone['WorkoutFolder']!.add(row['id']);
      }
    }
  }

  /// Once it is known which workouts and plans stay.
  void _takeExercises() {
    for (final row in _added['Exercise']!) {
      final slug = row['slug'];
      if (_isIntact('Exercise', row) &&
          _hasSameSwitch(slug) &&
          !_isUsed('WorkoutExercise', const ['exerciseSlug'], slug) &&
          !_isUsed('ExerciseSwitch', const ['fromSlug', 'toSlug'], slug)) {
        _gone['Exercise']!.add(slug);
        // Its switch goes with it.
        if (_here['GymMachine']!.containsKey(slug)) {
          _gone['GymMachine']!.add(slug);
        }
      }
    }
  }

  /// Whether [slug] takes plates as it did when it was added.
  bool _hasSameSwitch(Object? slug) {
    final added = _added['GymMachine']!
        .where((row) => row['exerciseSlug'] == slug)
        .firstOrNull;
    return added?['loadsPlates'] == _here['GymMachine']![slug]?['loadsPlates'];
  }

  /// Whether a row that stays names [id].
  bool _isUsed(String table, List<String> columns, Object? id) =>
      _of(table).any(
        (row) =>
            columns.any((column) => row[column] == id) &&
            !_gone[table]!.contains(row['id']) &&
            !_done.earlier.contains((table: table, id: row['id'])),
      );

  /// Whether [row] and all that belongs to it are as they were added.
  bool _isIntact(String table, Row row) {
    final id = row[mergedTables[table]];
    final here = _here[table]![id];
    final places = _places[table] ?? const {};
    if (here == null ||
        !row.entries.every(
          (column) =>
              places.contains(column.key) || here[column.key] == column.value,
        )) {
      return false;
    }
    return _owned
        .where((link) => link.parent == table)
        .every((link) => _hasSameChildren(link.table, link.column, id));
  }

  bool _hasSameChildren(String table, String column, Object? id) {
    final (:added, :now) = _children['$table.$column']!;
    final before = added[id] ?? const [];
    return before.length == (now[id]?.length ?? 0) &&
        before.every((child) => _isIntact(table, child));
  }

  void _take(String table, Object? id) {
    _gone[table]!.add(id);
    for (final link in _owned.where((link) => link.parent == table)) {
      final now = _children['${link.table}.${link.column}']!.now;
      for (final child in now[id] ?? const <Row>[]) {
        _take(link.table, child['id']);
      }
    }
  }
}
