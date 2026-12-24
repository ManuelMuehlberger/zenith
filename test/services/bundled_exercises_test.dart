import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:toml/toml.dart';
import 'package:zenith/models/exercise.dart';
import 'package:zenith/services/bundled_exercises.dart';
import 'package:zenith/services/dao/exercise_dao.dart';
import 'package:zenith/services/database_helper.dart';

import '../helpers/test_database.dart';

/// These run against the file that ships with the app, because mistakes in it
/// used to drop exercises without anyone noticing.
void main() {
  useTestDatabase();

  final dao = ExerciseDao();

  test('every bundled exercise reaches the database', () async {
    final toml = TomlDocument.parse(
      File(BundledExercises.asset).readAsStringSync(),
    ).toMap();
    final slugs = [for (final entry in toml.values) (entry as Map)['slug']];

    final stored = await dao.getAllExercises();

    expect(slugs, hasLength(slugs.toSet().length), reason: 'duplicate slugs');
    expect({for (final e in stored) e.slug}, slugs.toSet());
  });

  test('timed cardio machines are stored as cardio', () async {
    final cardio = (await dao.getAllExercises())
        .where((e) => e.type == ExerciseType.cardio)
        .map((e) => e.slug);

    expect(cardio, containsAll(['stationary-bike', 'rowing-machine']));
    expect(cardio, isNot(contains('jumping-lunge')));
  });

  test('syncing refreshes bundled exercises and keeps custom ones', () async {
    final db = await DatabaseHelper().database;
    await db.update('Exercise', {'muscleActivation': null, 'name': 'Old'});
    await db.update(
      'Exercise',
      {'isCustom': 1, 'name': 'Mine'},
      where: 'slug = ?',
      whereArgs: ['plank'],
    );

    await BundledExercises.sync(db);

    final bench = await dao.getExerciseBySlug('bench-press');
    expect(bench!.name, 'Bench Press');
    expect(bench.muscleActivation, isNotEmpty);
    expect((await dao.getExerciseBySlug('plank'))!.name, 'Mine');
  });

  test('an exercise that is in use keeps its type', () async {
    final db = await DatabaseHelper().database;
    await db.update('Exercise', {'type': 'strength'});
    await db.insert('WorkoutExercise', {
      'id': 'e',
      'workoutId': 'w',
      'exerciseSlug': 'rowing-machine',
    });

    await BundledExercises.sync(db);

    final rowing = await dao.getExerciseBySlug('rowing-machine');
    final bike = await dao.getExerciseBySlug('stationary-bike');
    expect(rowing!.type, ExerciseType.strength);
    expect(bike!.type, ExerciseType.cardio);
  });

  test('the machines with plates are bundled ones, and marked', () async {
    final stored = await dao.getAllExercises();
    final marked = stored.where((e) => e.loadsPlates).toList();

    expect({for (final e in marked) e.slug}, BundledExercises.plateMachines);
    expect(marked.map((e) => e.equipment).toSet(), {'Machine'});
  });
}
