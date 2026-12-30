import '../../data/starter_plans.dart';
import '../dao/cover_assignment.dart';
import 'merge_rows.dart';

/// Every value of the exercises and sets of a plan, without the ids, so that
/// two plans can be compared.
// policy: allow-public-api a part of adding a backup.
List<Object?> planContent(
  String planId, {
  required Map<Object?, List<Row>> exercises,
  required Map<Object?, List<Row>> sets,
}) => [
  for (final exercise in inOrder(exercises[planId] ?? const [])) ...[
    ..._without(exercise, const {'id', 'workoutTemplateId', 'orderIndex'}),
    for (final set in inOrder(sets[exercise['id']] ?? const [], 'setIndex'))
      ..._without(set, const {'id', 'workoutExerciseId'}),
  ],
];

/// As the app lists them: by the order, then as stored.
// policy: allow-public-api a part of adding a backup.
List<Row> inOrder(List<Row> rows, [String column = 'orderIndex']) {
  int place((int, Row) entry) => entry.$2[column] as int? ?? -1;
  final sorted = [...rows.indexed]
    ..sort((a, b) {
      final byOrder = place(a).compareTo(place(b));
      return byOrder != 0 ? byOrder : a.$1.compareTo(b.$1);
    });
  return [for (final (_, row) in sorted) row];
}

/// By the names of the columns, as their order can differ after an upgrade.
List<Object?> _without(Row row, Set<String> columns) => [
  for (final column in row.keys.toList()..sort())
    if (!columns.contains(column)) (column, row[column]),
];

/// The ids of the ready-made plans that are exactly as the app writes them and
/// that no workout was started from. Nothing in the data marks a ready-made
/// plan. So every column has to be what the app would write now, also the cover
/// of its place in the list and the rest of the profile. A plan with anything
/// else in it counts as one of the person.
// policy: allow-public-api a part of adding a backup.
Set<String> untouchedReadyMade(Rows rows) {
  final used = {
    for (final workout in rows['Workout'] ?? const <Row>[])
      workout['templateId'],
    for (final draft in rows['PlanDraft'] ?? const <Row>[]) draft['planId'],
  };
  final rest = rows['UserData']?.firstOrNull?['restSeconds'] ?? 120;
  final exercises = grouped(
    rows['WorkoutExercise'] ?? const [],
    'workoutTemplateId',
  );
  final sets = grouped(rows['WorkoutSet'] ?? const [], 'workoutExerciseId');
  return {
    for (final plan in rows['WorkoutTemplate'] ?? const <Row>[])
      if (!used.contains(plan['id']) &&
          _isStarter(plan, exercises: exercises, sets: sets, rest: rest))
        plan['id']! as String,
  };
}

/// Whether [row] has the values of [expected] and nothing in its other columns.
bool _isExactly(Row row, Row expected, Set<String> ids) => row.entries.every(
  (column) => ids.contains(column.key) || column.value == expected[column.key],
);

bool _isStarter(
  Row plan, {
  required Map<Object?, List<Row>> exercises,
  required Map<Object?, List<Row>> sets,
  required Object? rest,
}) {
  final starter = starterPlans.values
      .expand((workouts) => workouts)
      .where((workout) => workout.name == plan['name'])
      .firstOrNull;
  final place = plan['orderIndex'];
  if (starter == null || place is! int || place < 0) return false;
  final cover = CoverAssignment.rotation(place);
  if (!_isExactly(
    plan,
    {
      'name': starter.name,
      'orderIndex': place,
      'coverStyle': cover.style,
      'coverColor': cover.color,
    },
    const {'id'},
  )) {
    return false;
  }
  final own = inOrder(exercises[plan['id']] ?? const []);
  return own.length == starter.exercises.length &&
      own.indexed.every((entry) {
        final (index, row) = entry;
        final planned = starter.exercises[index];
        final ownSets = inOrder(sets[row['id']] ?? const [], 'setIndex');
        return _isExactly(
              row,
              {
                'exerciseSlug': planned.slug,
                'orderIndex': index,
                'weightWay': 'last',
              },
              const {'id', 'workoutTemplateId'},
            ) &&
            ownSets.length == planned.sets &&
            ownSets.indexed.every(
              (set) => _isExactly(
                set.$2,
                {
                  'setIndex': set.$1,
                  'targetReps': planned.reps,
                  'targetWeight': 0,
                  'targetRestSeconds': rest,
                  'isCompleted': 0,
                  'kind': 'normal',
                },
                const {'id', 'workoutExerciseId'},
              ),
            );
      });
}
