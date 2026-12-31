/// Which columns belong together in the sync. A column that has its default is
/// not written, so a new one with a default changes nothing on any phone.
// policy: allow-public-api the one list of what is synced.
typedef Columns = Map<String, Object?>;

/// A table whose rows are made of several parts that change on their own.
// policy: allow-public-api the one list of what is synced.
final class RootTable {
  const RootTable(
    this.kind,
    this.table, {
    this.id = 'id',
    required this.parts,
    this.fixed = const {},
  });

  /// The first word of its keys.
  final String kind;
  final String table;

  /// The column that names a row.
  final String id;

  final Map<String, Columns> parts;

  /// What every row of this kind has.
  final Columns fixed;
}

/// A table whose rows are one part each.
// policy: allow-public-api the one list of what is synced.
final class SingleTable {
  const SingleTable(
    this.kind,
    this.table, {
    required this.id,
    required this.columns,
  });

  final String kind;
  final String table;
  final List<String> id;
  final Columns columns;
}

const planTable = RootTable(
  'plan',
  'WorkoutTemplate',
  parts: {
    'name': {'name': ''},
    'place': {'folderId': null},
    'cover': _cover,
    'about': {'description': null, 'notes': null, 'lastUsed': null},
  },
);

/// Only finished ones. A running workout stays on its phone.
const workoutTable = RootTable(
  'workout',
  'Workout',
  fixed: {'status': finishedStatus},
  parts: {
    'about': {
      'name': '',
      'description': null,
      'templateId': null,
      'folderId': null,
      'lastUsed': null,
      'orderIndex': null,
    },
    'time': {'startedAt': null, 'completedAt': null},
    'mood': {'mood': null, 'notes': null},
    'cover': _cover,
  },
);
const finishedStatus = 2;

/// Own ones. Those of the app come with the app.
const exerciseTable = RootTable(
  'exercise',
  'Exercise',
  id: 'slug',
  fixed: {'isCustom': 1},
  parts: {
    'name': {'name': ''},
    'picture': {'image': null},
    'archived': {'isArchived': 0},
    'about': {
      'primaryMuscleGroup': '',
      'secondaryMuscleGroups': null,
      'instructions': null,
      'equipment': null,
      'animation': null,
      'muscleActivation': null,
      'exerciseIntensity': 1,
      'isBodyWeightExercise': 0,
      'type': 'strength',
      'logsLevel': 1,
    },
  },
);

const gymTable = RootTable(
  'gym',
  'Gym',
  parts: {
    'name': {'name': ''},
    'orderIndex': {'orderIndex': 0},
    'platesOffKg': {'platesOffKg': '15'},
    'platesOffLb': {'platesOffLb': ''},
    'dumbbellsKg': {'dumbbellsKg': ''},
    'dumbbellsLb': {'dumbbellsLb': ''},
    'highestLevel': {'highestLevel': 20},
  },
);

/// The one profile. Its id differs between phones, so its keys say [profileId].
const profileTable = RootTable(
  'profile',
  'UserData',
  parts: {
    'name': {'name': ''},
    'units': {'units': 'metric'},
    'createdAt': {'createdAt': ''},
    'figure': {'figure': 'female'},
    'weeklyGoal': {'weeklyGoal': 3},
    'restSeconds': {'restSeconds': 120},
    'vibrate': {'vibrate': 1},
    'restSound': {'restSound': 0},
    'restTimer': {'restTimer': 1},
    'plateColours': {'plateColours': 'zenith'},
  },
);
const profileId = 'me';

const _cover = {'coverStyle': null, 'coverColor': null, 'coverImage': null};

const rootTables = [
  planTable,
  workoutTable,
  exerciseTable,
  gymTable,
  profileTable,
];

const folderTable = SingleTable(
  'folder',
  'WorkoutFolder',
  id: ['id'],
  columns: {'name': '', 'depth': 0},
);

/// The profile a weight belongs to is that of the phone.
const weightTable = SingleTable(
  'weight',
  'WeightEntry',
  id: ['id'],
  columns: {'timestamp': '', 'value': 0},
);

/// The number of a row is only unique on its phone.
const switchTable = SingleTable(
  'switch',
  'ExerciseSwitch',
  id: ['workoutId', 'switchedAt', 'fromSlug', 'toSlug'],
  columns: {},
);

const singleTables = [
  folderTable,
  weightTable,
  SingleTable(
    'machine',
    'GymMachine',
    id: ['gymId', 'exerciseSlug'],
    columns: {'loadsPlates': 0},
  ),
  switchTable,
];

/// An exercise of a plan or workout is one part with its sets. The app gives
/// the sets of a plan new ids with every change, so as parts of their own two
/// changes would add up.
const entryKind = 'entry';
const entryColumns = {
  'exerciseSlug': '',
  'notes': null,
  'weightWay': 'last',
  'topReps': null,
};
const setColumns = {
  'targetReps': null,
  'targetWeight': null,
  'targetRestSeconds': null,
  'targetDurationSeconds': null,
  'targetDifficulty': null,
  'actualReps': null,
  'actualWeight': null,
  'actualDurationSeconds': null,
  'actualDifficulty': null,
  'isCompleted': 0,
  'kind': 'normal',
  'startReps': null,
  'startWeight': null,
  'changedReps': null,
  'changedWeight': null,
};

/// The achievements of a workout are one part of it.
const awardsPart = 'awards';
const awardColumns = {
  'ruleId': '',
  'type': '',
  'title': '',
  'reason': '',
  'earnedAt': '',
  'metricsJson': '',
};

/// An exercise of the app that something names. It is written once, for an app
/// that does not have it yet, and never replaces one.
const bundledKind = 'bundled';
const bundledColumns = {
  'name': '',
  'primaryMuscleGroup': '',
  'equipment': null,
  'type': 'strength',
  'logsLevel': 1,
};

/// Says whether a plan, workout, exercise or gym is there.
const lifePart = 'life';

/// Where rows stand in a list. It is a list of ids, as single numbers of two
/// phones would mix to an order nobody made.
const orderKind = 'order';

/// The columns that say where a row belongs or stands, which the sync writes in
/// another way, and those that stay on the phone: ids of the profile, and what
/// only an earlier version of the app used.
// policy: allow-public-api a test holds every column to be in one of the lists.
const otherColumns = {
  'WorkoutTemplate': {'id', 'orderIndex'},
  'Workout': {'id', 'status'},
  'Exercise': {'slug', 'isCustom', 'loadsPlates'},
  'Gym': {'id'},
  'UserData': {
    'id',
    'platesOffKg',
    'platesOffLb',
    'dumbbellsKg',
    'dumbbellsLb',
  },
  'WorkoutFolder': {'id', 'orderIndex'},
  'WeightEntry': {'id', 'userDataId'},
  'GymMachine': {'gymId', 'exerciseSlug'},
  'ExerciseSwitch': {'id', 'workoutId', 'switchedAt', 'fromSlug', 'toSlug'},
  'WorkoutExercise': {'id', 'workoutId', 'workoutTemplateId', 'orderIndex'},
  'WorkoutSet': {'id', 'workoutExerciseId', 'setIndex'},
  'WorkoutAchievement': {'id', 'workoutId'},
};

/// The columns that hold numbers. All others hold text.
const wholeColumns = {
  'mood',
  'orderIndex',
  'depth',
  'isArchived',
  'isBodyWeightExercise',
  'logsLevel',
  'highestLevel',
  'weeklyGoal',
  'restSeconds',
  'vibrate',
  'restSound',
  'restTimer',
  'loadsPlates',
  'topReps',
  'targetReps',
  'targetRestSeconds',
  'targetDurationSeconds',
  'targetDifficulty',
  'actualReps',
  'actualDurationSeconds',
  'actualDifficulty',
  'isCompleted',
  'startReps',
  'changedReps',
};
const realColumns = {
  'value',
  'exerciseIntensity',
  'targetWeight',
  'actualWeight',
  'startWeight',
  'changedWeight',
};

/// The app cannot read a row with another text than a time in them.
const timeColumns = {
  'timestamp',
  'startedAt',
  'completedAt',
  'createdAt',
  'earnedAt',
  'switchedAt',
};

/// A fixed list, and unsaved changes of an earlier version.
// policy: allow-public-api a test holds every table to be in one of the lists.
const unsyncedTables = {'MuscleGroup', 'PlanDraft'};

/// Every table the sync reads.
const syncedTables = [
  'Exercise',
  'UserData',
  'Gym',
  'GymMachine',
  'WorkoutFolder',
  'WorkoutTemplate',
  'Workout',
  'WorkoutExercise',
  'WorkoutSet',
  'WorkoutAchievement',
  'ExerciseSwitch',
  'WeightEntry',
];
