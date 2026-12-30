import 'package:uuid/uuid.dart';

/// One stored row, with all its columns.
// policy: allow-public-api a part of adding a backup.
typedef Row = Map<String, Object?>;

/// The rows of a database by table, in the order they are stored.
// policy: allow-public-api a part of adding a backup.
typedef Rows = Map<String, List<Row>>;

// policy: allow-public-api a part of adding a backup.
typedef TableRow = ({String table, Row row});

/// The tables that adding a backup writes, each with the column that names a
/// row. Parents come before what belongs to them.
const mergedTables = {
  'Exercise': 'slug',
  // Rows come and go with their exercise, so its slug names them.
  'GymMachine': 'exerciseSlug',
  'WorkoutFolder': 'id',
  'WorkoutTemplate': 'id',
  'Workout': 'id',
  'WorkoutExercise': 'id',
  'WorkoutSet': 'id',
  'WorkoutAchievement': 'id',
  'ExerciseSwitch': 'id',
  'WeightEntry': 'id',
};

/// The tables that stay as they are on the phone: the profile and the gym with
/// their settings, a fixed list, and unsaved changes of an earlier version, which
/// would change a workout of the phone at the next start.
// policy: allow-public-api a test holds every table to be in one of the lists.
const leftTables = {'UserData', 'Gym', 'MuscleGroup', 'PlanDraft'};

/// Which column of which table names the row it belongs to.
const parentColumns = [
  (table: 'WorkoutTemplate', column: 'folderId', parent: 'WorkoutFolder'),
  (
    table: 'WorkoutExercise',
    column: 'workoutTemplateId',
    parent: 'WorkoutTemplate',
  ),
  (table: 'WorkoutExercise', column: 'workoutId', parent: 'Workout'),
  (table: 'WorkoutSet', column: 'workoutExerciseId', parent: 'WorkoutExercise'),
  (table: 'WorkoutAchievement', column: 'workoutId', parent: 'Workout'),
];

/// The id for a row whose own one is taken. It is always the same one, so that
/// a backup that is added again finds what it brought.
// policy: allow-public-api a part of adding a backup.
String otherId(String id) =>
    const Uuid().v5(Namespace.url.value, 'zenith-backup:$id');

// policy: allow-public-api a part of adding a backup.
String textKey(Object? name) => '${name ?? ''}'.trim().toLowerCase();

// policy: allow-public-api a part of adding a backup.
Map<Object?, List<Row>> grouped(List<Row> rows, String column) {
  final groups = <Object?, List<Row>>{};
  for (final row in rows) {
    (groups[row[column]] ??= []).add(row);
  }
  return groups;
}

/// What is on the phone, and the ids that are taken there.
// policy: allow-public-api a part of adding a backup.
class PhoneRows {
  PhoneRows(this._rows) {
    for (final MapEntry(key: table, value: column) in mergedTables.entries) {
      _byId[table] = {for (final row in this[table]) row[column]: row};
      _taken[table] = {..._byId[table]!.keys};
    }
    // Rows can be left over whose parent is gone. A new row with its id would
    // take them in.
    for (final (:table, :column, :parent) in parentColumns) {
      _taken[parent]!.addAll([for (final row in this[table]) ?row[column]]);
    }
  }

  final Rows _rows;
  final _byId = <String, Map<Object?, Row>>{};
  final _taken = <String, Set<Object?>>{};

  List<Row> operator [](String table) => _rows[table] ?? const [];

  Row? byId(String table, Object? id) => _byId[table]![id];

  /// The id under which the row [id] of a backup is on the phone, if it is.
  String? idOnPhone(String table, String id) =>
      [id, otherId(id)].where(_byId[table]!.containsKey).firstOrNull;

  /// [id], or another one if it is taken. It is taken from now on.
  String freeId(String table, String id) {
    var free = id;
    while (!_taken[table]!.add(free)) {
      free = otherId(free);
    }
    return free;
  }
}
