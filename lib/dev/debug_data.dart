import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

import '../data/exercise_pictures.dart';
import '../data/health_memory.dart';
import '../data/phone_store.dart';
import '../data/rest_timer.dart';
import '../domain/stores.dart';
import '../models/workout.dart';
import '../services/database_helper.dart';
import '../services/database_safety.dart';
import '../services/workout_achievement_service.dart';
import '../services/workout_service.dart';
import '../services/workout_session_service.dart';
import 'debug_history.dart';

/// Test data in the real database.
// policy: allow-public-api the DebugStore of the real app.
class DebugData implements DebugStore {
  DebugData({required this.reload, this.now = DateTime.now});

  /// Reads all stores again.
  final Future<void> Function() reload;
  final Clock now;

  @override
  Future<void> generateHistory() async {
    final db = await DatabaseHelper().database;
    final slugs = await db.query('Exercise', columns: ['slug']);
    final history = buildDebugHistory(
      today: now(),
      known: {for (final row in slugs) row['slug']! as String},
    );
    await _write(db, history, await _awarded(history.workouts));
    await reload();
  }

  /// The workouts with the achievements the app gives for them, one after the
  /// other as if they had been done.
  Future<List<Workout>> _awarded(List<Workout> workouts) async {
    final known = [...WorkoutService.instance.workouts];
    final result = <Workout>[];
    for (final workout in workouts) {
      final awards = await WorkoutAchievementService.instance
          .evaluateForWorkout(
            workout,
            history: known,
            earnedAt: workout.completedAt,
          );
      final awarded = workout.copyWith(achievements: awards);
      known.add(awarded);
      result.add(awarded);
      // Lets the page draw, to show that something happens.
      if (result.length % 20 == 0) await Future<void>.delayed(Duration.zero);
    }
    return result;
  }

  /// Everything or nothing. New rows go after those that are there.
  Future<void> _write(
    Database db,
    DebugHistory history,
    List<Workout> workouts,
  ) => db.transaction((txn) async {
    Future<int> next(String table) async {
      final rows = await txn.rawQuery(
        'SELECT IFNULL(MAX(orderIndex), -1) + 1 FROM $table',
      );
      return rows.single.values.single! as int;
    }

    final batch = txn.batch();
    var folderIndex = await next('WorkoutFolder');
    for (final folder in history.folders) {
      batch.insert(
        'WorkoutFolder',
        folder.copyWith(orderIndex: folderIndex++).toMap(),
      );
    }
    var planIndex = await next('WorkoutTemplate');
    for (final (:template, :exercises) in history.plans) {
      batch.insert(
        'WorkoutTemplate',
        template.copyWith(orderIndex: planIndex++).toMap(),
      );
      _addExercises(batch, exercises);
    }
    for (final workout in workouts) {
      batch.insert('Workout', workout.toMap());
      _addExercises(batch, workout.exercises);
      for (final achievement in workout.achievements) {
        batch.insert('WorkoutAchievement', achievement.toMap());
      }
    }
    await _addWeights(txn, batch, history);
    await batch.commit(noResult: true);
  });

  void _addExercises(Batch batch, Iterable<DebugExercise> exercises) {
    for (final exercise in exercises) {
      batch.insert('WorkoutExercise', exercise.toMap());
      for (final set in exercise.sets) {
        batch.insert('WorkoutSet', set.toMap());
      }
    }
  }

  /// Only for a profile that is there, and only on days without an entry.
  Future<void> _addWeights(
    Transaction txn,
    Batch batch,
    DebugHistory history,
  ) async {
    final users = await txn.query('UserData', columns: ['id'], limit: 1);
    if (users.isEmpty) return;
    String day(DateTime time) =>
        time.toLocal().toIso8601String().substring(0, 10);
    final taken = {
      for (final row in await txn.query('WeightEntry', columns: ['timestamp']))
        day(DateTime.parse(row['timestamp']! as String)),
    };
    for (final entry in history.weights) {
      if (taken.contains(day(entry.timestamp))) continue;
      batch.insert('WeightEntry', {
        ...entry.toMap(),
        'userDataId': users.single['id'],
      });
    }
  }

  @override
  Future<void> clearAll() async {
    if (WorkoutSessionService.instance.hasActiveSession) {
      throw StateError('A workout is running.');
    }
    final helper = DatabaseHelper();
    await helper.close();
    final files = DatabaseFiles(await helper.databasePath);
    // The copies go first: the next start would bring the data back from them.
    for (final path in [files.lastGood, files.backup, files.staged]) {
      await DatabaseFiles.deleteDatabaseAt(path);
    }
    for (final path in ['${files.backup}.part', files.marker]) {
      await DatabaseFiles.deleteIfExists(path);
    }
    await DatabaseFiles.deleteDatabaseAt(files.path);
    await _deletePictures();
    await SessionMemory.erase();
    // Or the sync would bring the body weights back.
    await HealthMemory.erase();
    await StoredPhoneStore.erase();
    await reload();
  }

  Future<void> _deletePictures() async {
    final documents = await getApplicationDocumentsDirectory();
    final pictures = '${documents.path}/${ExercisePictures.folder}';
    // The second one holds the pictures of a restore that was cut off.
    for (final path in [pictures, '$pictures.import']) {
      final folder = Directory(path);
      if (await folder.exists()) await folder.delete(recursive: true);
    }
  }
}
