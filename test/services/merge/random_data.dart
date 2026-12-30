import 'dart:math';

import 'package:zenith/data/starter_plans.dart';
import 'package:zenith/domain/plan.dart';
import 'package:zenith/services/dao/cover_assignment.dart';

import 'merge_fixtures.dart';

/// Two phones that share a past: equal ids and names, changes on either side,
/// rows whose parent is gone, empty tables, missing values. The same seed gives
/// the same data.
class RandomPair {
  RandomPair(int seed) : _random = Random(seed) {
    // One past that both sides have parts of.
    for (final data in [phone, backup]) {
      _fill(data, isPhone: data == phone);
    }
  }

  final Random _random;
  final phone = Data();
  final backup = Data(user: 'other');

  /// The ids of the ready-made plans that nobody touched on the phone.
  final readyMade = <String>{};
  final pictures = <String, List<int>>{};
  final phonePictures = <String, List<int>>{};

  bool _chance(double share) => _random.nextDouble() < share;
  T _one<T>(List<T> from) => from[_random.nextInt(from.length)];

  void _fill(Data data, {required bool isPhone}) {
    final files = isPhone ? phonePictures : pictures;
    if (!isPhone && _chance(.1)) data['UserData'].clear();
    for (final slug in ['squat', 'bench-press', if (_chance(.5)) 'retired']) {
      data.exercise(slug, slug, own: false);
    }
    if (_chance(.85)) _exercises(data, files);
    final slugs = [
      for (final row in data['Exercise']) '${row['slug']}',
      if (_chance(.2)) 'unknown',
    ];
    if (isPhone && _chance(.4)) _readyMade(data);
    if (_chance(.85)) _plans(data, slugs, files);
    if (_chance(.9)) _workouts(data, slugs, files);
    if (_chance(.8)) _weights(data);
    _orphans(data, slugs);
  }

  void _exercises(Data data, Map<String, List<int>> files) {
    for (final slug in ['custom-a', 'custom-b', 'custom-c', 'custom-d']) {
      if (_chance(.5)) continue;
      final image = _chance(.4) ? '${_one(['x', 'y', 'z'])}.png' : '';
      data.exercise(
        slug,
        _one(['Sled', ' sled', 'Rope', 'Carry']),
        deleted: _chance(.25),
        type: _chance(.2) ? 'cardio' : 'strength',
        image: image,
      );
      if (_chance(.4)) {
        data.add('GymMachine', {
          'gymId': 'main',
          'exerciseSlug': slug,
          'loadsPlates': 1,
        });
      }
      if (image.isNotEmpty && _chance(.8)) {
        files[image] = [_random.nextInt(3)];
      }
    }
  }

  void _readyMade(Data data) {
    final workouts = starterPlans[StarterPlan.fullBody]!;
    for (final (index, workout) in workouts.indexed) {
      final id = 'ready$index';
      final cover = CoverAssignment.rotation(index);
      data.add('WorkoutTemplate', {
        'id': id,
        'name': workout.name,
        'orderIndex': index,
        'coverStyle': cover.style,
        'coverColor': cover.color,
      });
      final isTouched = _chance(.3);
      for (final (place, exercise) in workout.exercises.indexed) {
        data.add('WorkoutExercise', {
          'id': '$id-e$place',
          'workoutTemplateId': id,
          'exerciseSlug': exercise.slug,
          'orderIndex': place,
          'weightWay': 'last',
        });
        for (var set = 0; set < exercise.sets; set++) {
          data.add('WorkoutSet', {
            'id': '$id-e$place-s$set',
            'workoutExerciseId': '$id-e$place',
            'setIndex': set,
            'targetReps': exercise.reps,
            'targetWeight': isTouched ? 20.0 : 0.0,
            'targetRestSeconds': 120,
            'isCompleted': 0,
            'kind': 'normal',
          });
        }
      }
      if (!isTouched) readyMade.add(id);
    }
  }

  void _plans(Data data, List<String> slugs, Map<String, List<int>> files) {
    for (final id in ['f1', 'f2', 'f3']) {
      if (_chance(.5)) data.folder(id, _one(['Gym', 'gym ', 'Travel']));
    }
    for (final id in ['p1', 'p2', 'p3', 'p4', 'p5']) {
      if (_chance(.4)) continue;
      final cover = _chance(.2) ? 'cover_$id.jpg' : null;
      if (cover != null) files[cover] = [_random.nextInt(2)];
      data.plan(
        id,
        _one(['Push', ' push', 'Pull', 'Full body A', 'Full body B']),
        slugs: [for (var i = 0; i < _random.nextInt(3); i++) _one(slugs)],
        folder: _chance(.5) ? _one(['f1', 'f2', 'f3', 'gone']) : null,
        place: _random.nextInt(4),
        kg: _one([0.0, 60.0, 62.5]),
        cover: cover,
      );
    }
    _mix(data, 'WorkoutTemplate', 'orderIndex');
  }

  void _workouts(Data data, List<String> slugs, Map<String, List<int>> files) {
    for (var i = 0; i < 9; i++) {
      if (_chance(.4)) continue;
      final id = 'w$i';
      final cover = _chance(.2) ? 'cover_w$i.jpg' : null;
      if (cover != null) files[cover] = [_random.nextInt(2)];
      data.workout(
        id,
        slugs: [for (var i = 0; i < _random.nextInt(4); i++) _one(slugs)],
        plan: _chance(.7)
            ? _one(['p1', 'p2', 'p3', 'p4', 'p5', 'ready0', 'gone', 'w1'])
            : null,
        status: _chance(.15) ? _random.nextInt(2) : 2,
        at: DateTime(2026, 1, 1 + _random.nextInt(6), 18),
        kg: _one([0.0, 40.0, 62.5]),
        cover: cover,
        notes: _chance(.3) ? _one(['good', 'hard']) : null,
      );
      if (_chance(.4)) data.award('a${_random.nextInt(1000)}-$i', id);
    }
    for (var i = 1; i < 5; i++) {
      if (_chance(.5)) {
        data.switched(i, 'w${_random.nextInt(9)}', _one(slugs), _one(slugs));
      }
    }
    // The ids of rows inside workouts clash with those of the other side, and
    // some values are missing.
    for (final (table, column, child) in const [
      ('WorkoutExercise', 'id', 'WorkoutSet'),
      ('WorkoutSet', 'id', null),
    ]) {
      for (final (index, row) in data[table].indexed) {
        if ('${row[column]}'.startsWith('ready') || !_chance(.15)) continue;
        final old = row[column];
        final id = 'shared-$table-$index';
        row[column] = id;
        if (child == null) continue;
        for (final set in data[child]) {
          if (set['workoutExerciseId'] == old) set['workoutExerciseId'] = id;
        }
      }
    }
    for (final table in ['WorkoutSet', 'WorkoutExercise']) {
      _mix(data, table, table == 'WorkoutSet' ? 'actualReps' : 'orderIndex');
    }
    for (final row in data['Workout']) {
      if (_chance(.1)) row['startedAt'] = null;
      if (_chance(.1)) row['completedAt'] = null;
      if (_chance(.2)) row['folderId'] = _one(['f1', 'f2', 'gone']);
    }
  }

  /// Leaves some values of [column] out.
  void _mix(Data data, String table, String column) {
    for (final row in data[table]) {
      if ('${row['id']}'.startsWith('ready')) continue;
      if (_chance(.1)) row[column] = null;
    }
  }

  void _weights(Data data) {
    final user = data == phone ? 'me' : 'other';
    for (var i = 0; i < 8; i++) {
      if (_chance(.4)) continue;
      final id = _chance(.3) ? 'health:$i' : 'k$i';
      data.weight(
        id,
        DateTime(2026, 1, 1 + _random.nextInt(9), _random.nextInt(24)),
        70 + _random.nextInt(9).toDouble(),
        user: user,
      );
    }
  }

  /// What earlier versions left behind: rows whose parent is gone.
  void _orphans(Data data, List<String> slugs) {
    if (_chance(.3)) {
      final id = 'w${_random.nextInt(9)}';
      data['Workout'].removeWhere((row) => row['id'] == id);
    }
    if (_chance(.2)) {
      final id = 'p${1 + _random.nextInt(5)}';
      data['WorkoutTemplate'].removeWhere((row) => row['id'] == id);
    }
    if (_chance(.2) && data['WorkoutExercise'].isNotEmpty) {
      final gone = _one(data['WorkoutExercise']);
      if (!'${gone['id']}'.startsWith('ready')) {
        data['WorkoutExercise'].remove(gone);
      }
    }
  }
}
