import 'package:zenith/services/merge/merge_rows.dart';

/// Builds the rows of a phone or a backup with all columns that a person
/// fills. Ids are given, so that both sides can share them.
class Data {
  Data({String user = 'me', int restSeconds = 120}) {
    add('UserData', {
      'id': user,
      'name': 'Alex',
      'units': 'metric',
      'createdAt': '2026-01-01T00:00:00.000',
      'restSeconds': restSeconds,
    });
  }

  /// Without a profile.
  Data.empty();

  final Rows rows = {
    for (final table in [...mergedTables.keys, ...leftTables]) table: <Row>[],
  };

  List<Row> operator [](String table) => rows[table]!;

  void add(String table, Row row) => rows[table]!.add(row);

  void exercise(
    String slug,
    String name, {
    bool own = true,
    bool deleted = false,
    String type = 'strength',
    String image = '',
  }) => add('Exercise', {
    'slug': slug,
    'name': name,
    'primaryMuscleGroup': 'Chest',
    'equipment': 'Barbell',
    'image': image,
    'isCustom': own ? 1 : 0,
    'isArchived': deleted ? 1 : 0,
    'type': type,
    'loadsPlates': 0,
  });

  void folder(String id, String name, {int place = 0}) =>
      add('WorkoutFolder', {'id': id, 'name': name, 'orderIndex': place});

  /// A plan with one exercise for each of [slugs], with two sets each. The ids
  /// of its rows start with [id].
  void plan(
    String id,
    String name, {
    List<String> slugs = const ['bench-press'],
    String? folder,
    int place = 0,
    double kg = 60,
    String? cover,
  }) {
    add('WorkoutTemplate', {
      'id': id,
      'name': name,
      'folderId': folder,
      'orderIndex': place,
      'coverStyle': 'rings',
      'coverColor': 'night',
      'coverImage': cover,
    });
    _exercises(id, slugs, {'workoutTemplateId': id}, kg: kg);
  }

  /// A workout with one exercise for each of [slugs], with two sets each.
  void workout(
    String id, {
    String? name,
    List<String> slugs = const ['bench-press'],
    String? plan,
    int status = 2,
    DateTime? at,
    double kg = 60,
    String? cover,
    String? notes,
  }) {
    final start = at ?? DateTime(2026, 3, 4, 18);
    add('Workout', {
      'id': id,
      'name': name ?? id,
      'notes': notes,
      'status': status,
      'templateId': plan,
      'startedAt': start.toIso8601String(),
      'completedAt': status == 2
          ? start.add(const Duration(hours: 1)).toIso8601String()
          : null,
      'mood': 3,
      'coverStyle': 'rings',
      'coverColor': 'night',
      'coverImage': cover,
    });
    _exercises(id, slugs, {'workoutId': id}, kg: kg, done: true);
  }

  void _exercises(
    String id,
    List<String> slugs,
    Row owner, {
    required double kg,
    bool done = false,
  }) {
    for (final (index, slug) in slugs.indexed) {
      add('WorkoutExercise', {
        'id': '$id-e$index',
        'workoutTemplateId': null,
        'workoutId': null,
        ...owner,
        'exerciseSlug': slug,
        'orderIndex': index,
        'weightWay': 'last',
      });
      for (var set = 0; set < 2; set++) {
        add('WorkoutSet', {
          'id': '$id-e$index-s$set',
          'workoutExerciseId': '$id-e$index',
          'setIndex': set,
          'targetReps': 8,
          'targetWeight': kg,
          'targetRestSeconds': 120,
          'actualReps': done ? 8 - set : null,
          'actualWeight': done ? kg + 2.5 * set : null,
          'isCompleted': done ? 1 : 0,
          'kind': 'normal',
        });
      }
    }
  }

  void award(String id, String workout) => add('WorkoutAchievement', {
    'id': id,
    'workoutId': workout,
    'ruleId': 'first',
    'type': 'firstWorkout',
    'title': 'First',
    'reason': 'Your first workout',
    'earnedAt': '2026-03-04T19:00:00.000',
    'metricsJson': '{}',
  });

  void switched(int id, String workout, String from, String to) =>
      add('ExerciseSwitch', {
        'id': id,
        'workoutId': workout,
        'fromSlug': from,
        'toSlug': to,
        'switchedAt': '2026-03-04T18:10:00.000',
      });

  void weight(String id, DateTime at, double kg, {String user = 'me'}) =>
      add('WeightEntry', {
        'id': id,
        'userDataId': user,
        'timestamp': at.toIso8601String(),
        'value': kg,
      });
}

/// The rows that are added to [table], by their id.
Map<Object?, Row> byId(List<TableRow> added, String table) => {
  for (final row in added)
    if (row.table == table) row.row[mergedTables[table]]: row.row,
};
