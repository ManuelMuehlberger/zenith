import 'package:flutter/foundation.dart';

import '../../domain/backup_contents.dart';
import '../../models/gym.dart';
import '../../models/user_data.dart';
import '../../models/workout.dart';
import 'merge_exercises.dart';
import 'merge_rows.dart';
import 'ready_made.dart';

/// What adding a backup does: rows to insert, and ready-made plans that make
/// way. Every other row of the phone stays as it is.
// policy: allow-public-api what adding a backup writes.
class MergePlan {
  const MergePlan({
    required this.added,
    required this.madeWay,
    required this.earlier,
    required this.unknownSlugs,
    required this.contents,
  });

  /// Parents before what belongs to them.
  final List<TableRow> added;

  /// The ids of the ready-made plans of the phone that go.
  final Set<String> madeWay;

  /// Rows of the phone that already named a plan or exercise which is added,
  /// such as workouts of a plan that was deleted. They do not count as a use of
  /// it when the adding is taken back.
  final Set<({String table, Object? id})> earlier;

  /// Exercises that the backup names but does not have.
  final Set<String> unknownSlugs;

  final BackupContents contents;

  bool get isEmpty => added.isEmpty && madeWay.isEmpty;

  /// Whether carrying out both writes the same.
  bool isSameAs(MergePlan other) =>
      setEquals(madeWay, other.madeWay) &&
      added.length == other.added.length &&
      added.indexed.every((entry) {
        final (index, row) = entry;
        return row.table == other.added[index].table &&
            mapEquals(row.row, other.added[index].row);
      });

  /// The columns that hold the name of a picture.
  static const pictureColumns = {
    'Exercise': 'image',
    'WorkoutTemplate': 'coverImage',
    'Workout': 'coverImage',
  };

  /// The names of the pictures that the added rows show.
  Set<String> get pictures => {
    for (final (:table, :row) in added)
      if (row[pictureColumns[table]] case final String name?
          when name.isNotEmpty)
        name,
  };

  /// The same rows with other [names] for some pictures.
  MergePlan withPictures(Map<String, String> names) => MergePlan(
    added: [
      for (final (:table, :row) in added)
        if (names[row[pictureColumns[table]]] case final name?)
          (table: table, row: {...row, pictureColumns[table]!: name})
        else
          (table: table, row: row),
    ],
    madeWay: madeWay,
    earlier: earlier,
    unknownSlugs: unknownSlugs,
    contents: contents,
  );
}

/// Compares two databases of the same schema. The phone is right in all that
/// both have, so this only names rows that it lacks. Pure: the same rows give
/// the same plan, with the same new ids. Throws a [FormatException] if the
/// backup has a time that cannot be read.
// policy: allow-public-api what the app shows and writes.
MergePlan planMerge({required Rows phone, required Rows backup}) =>
    _Merge(phone, backup).plan();

/// Whether a person has data in [rows]: anything but a profile and untouched
/// ready-made plans.
// policy: allow-public-api decides between adding and restoring.
bool hasOwnData(Rows rows) {
  bool any(String table, bool Function(Row row) test) =>
      (rows[table] ?? const []).any(test);
  final readyMade = untouchedReadyMade(rows);
  return any(
        'Workout',
        (row) => row['status'] != WorkoutStatus.template.index,
      ) ||
      any('WeightEntry', (_) => true) ||
      any('WorkoutFolder', (_) => true) ||
      any('Exercise', (row) => row['isCustom'] == 1) ||
      any('WorkoutTemplate', (row) => !readyMade.contains(row['id']));
}

bool _isFinished(Row workout) =>
    workout['status'] == WorkoutStatus.completed.index;

class _Merge {
  _Merge(this._phoneRows, this._backup)
    : _phone = PhoneRows(_phoneRows),
      _exercises = grouped(_of(_backup, 'WorkoutExercise'), 'workoutId'),
      _planExercises = grouped(
        _of(_backup, 'WorkoutExercise'),
        'workoutTemplateId',
      ),
      _sets = grouped(_of(_backup, 'WorkoutSet'), 'workoutExerciseId'),
      _awards = grouped(_of(_backup, 'WorkoutAchievement'), 'workoutId'),
      _switches = grouped(_of(_backup, 'ExerciseSwitch'), 'workoutId'),
      _phoneSets = grouped(_of(_phoneRows, 'WorkoutSet'), 'workoutExerciseId');

  static List<Row> _of(Rows rows, String table) => rows[table] ?? const [];

  final Rows _phoneRows;
  final Rows _backup;
  final PhoneRows _phone;
  final Map<Object?, List<Row>> _exercises;
  final Map<Object?, List<Row>> _planExercises;
  final Map<Object?, List<Row>> _sets;
  final Map<Object?, List<Row>> _awards;
  final Map<Object?, List<Row>> _switches;
  final Map<Object?, List<Row>> _phoneSets;

  late final _slugs = ExerciseMerge(
    _phone,
    _of(_backup, 'Exercise'),
    entries: _of(_backup, 'WorkoutExercise'),
  );
  final _added = {for (final table in mergedTables.keys) table: <Row>[]};
  final _madeWay = <String>{};

  /// Plans and workouts of the backup by their id, as they are on the phone.
  final _plans = <String, String>{};
  final _workouts = <String, String>{};
  final _folders = <String, String>{};
  final _planNames = <String>[];

  MergePlan plan() {
    _addPlans();
    final (:onlyInBackup, :inBoth, :changed) = _addWorkouts();
    _addWeights();
    _added['Exercise']!.addAll(_slugs.added);
    _addMachines();
    final finished = _of(_backup, 'Workout').where(_isFinished);
    return MergePlan(
      added: [
        for (final MapEntry(key: table, value: rows) in _added.entries)
          for (final row in rows) (table: table, row: row),
      ],
      madeWay: _madeWay,
      earlier: _earlier(),
      unknownSlugs: _slugs.unknown,
      contents: BackupContents(
        onlyInBackup: onlyInBackup,
        inBoth: inBoth,
        onlyOnPhone:
            _phone['Workout'].where(_isFinished).length -
            _workouts.values
                .map((id) => _phone.byId('Workout', id))
                .nonNulls
                .where(_isFinished)
                .length,
        changed: changed,
        bodyWeights: _added['WeightEntry']!.length,
        ownExercises: _slugs.ownCount,
        plans: List.unmodifiable(_planNames),
        lastWorkout: finished
            .map((row) => row['startedAt'] ?? row['completedAt'])
            .whereType<String>()
            .map(DateTime.parse)
            .fold<DateTime?>(
              null,
              (last, at) => last == null || at.isAfter(last) ? at : last,
            ),
      ),
    );
  }

  /// An exercise that comes brings its switch, into the gym of the phone.
  void _addMachines() {
    Object? gymOf(Rows rows) => inOrder(_of(rows, 'Gym')).firstOrNull?['id'];
    final there = gymOf(_backup);
    final switches = {
      for (final row in _of(_backup, 'GymMachine'))
        if (row['gymId'] == there) row['exerciseSlug']: row,
    };
    for (final (:inBackup, :onPhone) in _slugs.addedSlugs) {
      final row = switches[inBackup];
      if (row == null) continue;
      _added['GymMachine']!.add({
        ...row,
        'gymId': gymOf(_phoneRows) ?? Gym.onlyId,
        'exerciseSlug': onPhone,
      });
    }
  }

  Set<({String table, Object? id})> _earlier() {
    final slugs = {for (final row in _added['Exercise']!) row['slug']};
    final plans = {for (final row in _added['WorkoutTemplate']!) row['id']};
    return {
      for (final (table, columns, names) in [
        ('Workout', const ['templateId'], plans),
        ('WorkoutExercise', const ['exerciseSlug'], slugs),
        ('ExerciseSwitch', const ['fromSlug', 'toSlug'], slugs),
      ])
        if (names.isNotEmpty)
          for (final row in _phone[table])
            if (columns.any((column) => names.contains(row[column])))
              (table: table, id: row['id']),
    };
  }

  // Plans and folders.

  void _addPlans() {
    final readyMade = untouchedReadyMade(_phoneRows);
    final readyMadeInBackup = untouchedReadyMade(_backup);
    final phoneExercises = grouped(
      _phone['WorkoutExercise'],
      'workoutTemplateId',
    );
    List<Object?> slugsOf(Object? id, Map<Object?, List<Row>> exercises) => [
      for (final row in inOrder(exercises[id] ?? const []))
        exercises == _planExercises
            ? _slugs.peek(row['exerciseSlug']! as String)
            : row['exerciseSlug'],
    ];
    for (final plan in inOrder(_of(_backup, 'WorkoutTemplate'))) {
      final id = plan['id']! as String;
      final here = _phone.idOnPhone('WorkoutTemplate', id);
      if (here != null) {
        _plans[id] = here;
        continue;
      }
      final named = _phone['WorkoutTemplate'].where(
        (row) =>
            !_madeWay.contains(row['id']) &&
            textKey(row['name']) == textKey(plan['name']),
      );
      final slugs = slugsOf(id, _planExercises);
      bool isSame(Row row) =>
          listEquals(slugs, slugsOf(row['id'], phoneExercises));
      // One of the person, or a ready-made one that says the same.
      final equal = named
          .where(
            (row) =>
                isSame(row) &&
                (!readyMade.contains(row['id']) ||
                    readyMadeInBackup.contains(id) ||
                    _hasSameContent(id, row['id']! as String, phoneExercises)),
          )
          .firstOrNull;
      if (equal != null) {
        _plans[id] = equal['id']! as String;
        continue;
      }
      final gives = named
          .where((row) => readyMade.contains(row['id']))
          .firstOrNull;
      // An empty hand gets nothing: a ready-made one stays for a ready-made one.
      if (gives != null) _madeWay.add(gives['id']! as String);
      _addPlan(plan);
    }
  }

  bool _hasSameContent(
    String id,
    String phoneId,
    Map<Object?, List<Row>> phoneExercises,
  ) => listEquals(
    planContent(id, exercises: _planExercises, sets: _sets),
    planContent(phoneId, exercises: phoneExercises, sets: _phoneSets),
  );

  void _addPlan(Row plan) {
    final id = plan['id']! as String;
    final free = _plans[id] = _phone.freeId('WorkoutTemplate', id);
    final folder = _folderFor(plan['folderId'] as String?);
    _planNames.add('${plan['name']}'.trim());
    _added['WorkoutTemplate']!.add({
      ...plan,
      'id': free,
      'folderId': folder,
      'orderIndex': _nextPlace(
        'WorkoutTemplate',
        (row) => row['folderId'] == folder,
      ),
    });
    _addExercises(_planExercises[id], {'workoutTemplateId': free});
  }

  /// After all of [table] that pass [test], also those that are added.
  int _nextPlace(String table, bool Function(Row row) test) {
    final siblings = [..._phone[table], ..._added[table]!].where(test);
    return siblings.fold(siblings.length, (next, row) {
      final place = row['orderIndex'] as int? ?? -1;
      return place >= next ? place + 1 : next;
    });
  }

  /// The folder of the phone for the folder [id] of the backup. One that the
  /// phone lacks is added with the first plan in it.
  String? _folderFor(String? id) {
    final folder = _of(
      _backup,
      'WorkoutFolder',
    ).where((row) => row['id'] == id).firstOrNull;
    if (id == null || folder == null) return null;
    final here =
        _folders[id] ??
        _phone.idOnPhone('WorkoutFolder', id) ??
        _phone['WorkoutFolder']
                .where((row) => textKey(row['name']) == textKey(folder['name']))
                .firstOrNull?['id']
            as String?;
    if (here != null) return _folders[id] = here;
    final free = _phone.freeId('WorkoutFolder', id);
    _added['WorkoutFolder']!.add({
      ...folder,
      'id': free,
      'orderIndex': _nextPlace('WorkoutFolder', (_) => true),
    });
    return _folders[id] = free;
  }

  // Workouts with everything in them.

  ({int onlyInBackup, int inBoth, int changed}) _addWorkouts() {
    final workouts = [
      for (final row in _of(_backup, 'Workout'))
        if (_isFinished(row)) row,
    ];
    final missing = <Row>[];
    var changed = 0;
    final phoneExercises = grouped(_phone['WorkoutExercise'], 'workoutId');
    for (final row in workouts) {
      final id = row['id']! as String;
      final here = _phone.idOnPhone('Workout', id);
      if (here == null) {
        missing.add(row);
        _workouts[id] = _phone.freeId('Workout', id);
      } else {
        _workouts[id] = here;
        if (!_isUnchanged(row, _phone.byId('Workout', here)!, phoneExercises)) {
          changed++;
        }
      }
    }
    for (final row in missing) {
      _addWorkout(row);
    }
    _addSwitches(missing);
    return (
      onlyInBackup: missing.length,
      inBoth: workouts.length - missing.length,
      changed: changed,
    );
  }

  void _addWorkout(Row workout) {
    final id = workout['id']! as String;
    final free = _workouts[id]!;
    final template = workout['templateId'];
    final folder = workout['folderId'];
    _added['Workout']!.add({
      ...workout,
      'id': free,
      'templateId': _plans[template] ?? _workouts[template] ?? template,
      'folderId':
          _folders[folder] ??
          (folder == null
              ? null
              : _phone.idOnPhone('WorkoutFolder', folder as String)),
    });
    _addExercises(_exercises[id], {'workoutId': free});
    for (final award in _awards[id] ?? const <Row>[]) {
      _added['WorkoutAchievement']!.add({
        ...award,
        'id': _phone.freeId('WorkoutAchievement', award['id']! as String),
        'workoutId': free,
      });
    }
  }

  void _addExercises(List<Row>? exercises, Row owner) {
    for (final exercise in exercises ?? const <Row>[]) {
      final free = _phone.freeId('WorkoutExercise', exercise['id']! as String);
      _added['WorkoutExercise']!.add({
        ...exercise,
        ...owner,
        'id': free,
        'exerciseSlug': _slugs.use(exercise['exerciseSlug']! as String),
      });
      for (final set in _sets[exercise['id']] ?? const <Row>[]) {
        _added['WorkoutSet']!.add({
          ...set,
          'id': _phone.freeId('WorkoutSet', set['id']! as String),
          'workoutExerciseId': free,
        });
      }
    }
  }

  /// The switches of a deleted workout stay on the phone, so they can be there
  /// already when it comes back. Their ids say in which order they were made.
  void _addSwitches(List<Row> workouts) {
    Object key(Row row) =>
        (row['workoutId'], row['fromSlug'], row['toSlug'], row['switchedAt']);
    final here = {for (final row in _phone['ExerciseSwitch']) key(row)};
    final missing = [
      for (final workout in workouts)
        for (final row in _switches[workout['id']] ?? const <Row>[])
          {
            ...row,
            'workoutId': _workouts[workout['id']],
            'fromSlug': _slugs.peek(row['fromSlug']! as String),
            'toSlug': _slugs.peek(row['toSlug']! as String),
          },
    ].where((row) => !here.contains(key(row))).toList();
    for (final workout in workouts) {
      for (final row in _switches[workout['id']] ?? const <Row>[]) {
        _slugs
          ..use(row['fromSlug']! as String)
          ..use(row['toSlug']! as String);
      }
    }
    final ids = {for (final row in _phone['ExerciseSwitch']) row['id']! as int};
    final isTaken = missing.any((row) => ids.contains(row['id']));
    var next = ids.fold(0, (last, id) => id > last ? id : last) + 1;
    missing.sort((a, b) => (a['id']! as int).compareTo(b['id']! as int));
    for (final row in missing) {
      _added['ExerciseSwitch']!.add(isTaken ? {...row, 'id': next++} : row);
    }
  }

  static const _shown = ['name', 'notes', 'mood', 'startedAt', 'completedAt'];
  static const _logged = [
    'actualReps',
    'actualWeight',
    'actualDurationSeconds',
    'actualDifficulty',
    'isCompleted',
    'kind',
  ];

  /// Whether a workout says the same on both sides, in what a person enters.
  bool _isUnchanged(
    Row backup,
    Row phone,
    Map<Object?, List<Row>> phoneExercises,
  ) {
    List<Object?> of(
      Row workout,
      List<Row>? exercises,
      Map<Object?, List<Row>> sets,
      String Function(String slug) slug,
    ) => [
      for (final column in _shown) workout[column],
      for (final exercise in inOrder(exercises ?? const [])) ...[
        slug(exercise['exerciseSlug']! as String),
        for (final set in inOrder(sets[exercise['id']] ?? const [], 'setIndex'))
          for (final column in _logged) set[column],
      ],
    ];
    return listEquals(
      of(backup, _exercises[backup['id']], _sets, _slugs.peek),
      of(phone, phoneExercises[phone['id']], _phoneSets, (slug) => slug),
    );
  }

  // Body weight.

  static DateTime _dayOf(DateTime time) {
    final local = time.toLocal();
    return DateTime(local.year, local.month, local.day);
  }

  /// One for each day without any on the phone: the one the app shows for that
  /// day, which is the last one entered in Zenith before one of the health app.
  void _addWeights() {
    final taken = {
      for (final row in _phone['WeightEntry'])
        if (DateTime.tryParse('${row['timestamp']}') case final time?)
          _dayOf(time),
    };
    DateTime at(Row row) => DateTime.parse(row['timestamp']! as String);
    int own(Row row) => WeightEntry.fromMap(row).isFromHealth ? 0 : 1;
    final entries = [..._of(_backup, 'WeightEntry')]
      ..sort((a, b) {
        final byOwn = own(a).compareTo(own(b));
        return byOwn != 0 ? byOwn : at(a).compareTo(at(b));
      });
    final byDay = {for (final row in entries) _dayOf(at(row)): row};
    final user = _phone['UserData'].firstOrNull?['id'];
    for (final MapEntry(key: day, value: row) in byDay.entries) {
      if (taken.contains(day)) continue;
      _added['WeightEntry']!.add({
        ...row,
        'id': _freeWeightId(row['id']! as String),
        'userDataId': user ?? row['userDataId'],
      });
    }
  }

  /// The start of the id says that the weight came from the health app.
  String _freeWeightId(String id) {
    if (_phone.byId('WeightEntry', id) == null) {
      return _phone.freeId('WeightEntry', id);
    }
    final isFromHealth = id.startsWith(WeightEntry.idFromHealth(''));
    final other = otherId(id);
    return _phone.freeId(
      'WeightEntry',
      isFromHealth ? WeightEntry.idFromHealth(other) : other,
    );
  }
}
