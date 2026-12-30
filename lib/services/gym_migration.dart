import 'package:sqflite/sqflite.dart';

import '../models/gym.dart';
import 'bundled_exercises.dart';

/// The version 30 upgrade, also for a new database: the settings of a gym move
/// into their own tables.
// policy: allow-public-api split out of DatabaseHelper, its only caller.
class GymMigration {
  const GymMigration._();

  /// Takes over the values of the columns that are not used any more. It has to
  /// run before bundled exercises are added, as those get no value in them.
  static Future<void> run(DatabaseExecutor db) async {
    await _createTables(db);
    // Only once, so that settings changed later are not overwritten.
    if ((await db.query('Gym', limit: 1)).isNotEmpty) return;
    await _takeOverGym(db);
    await _takeOverSwitches(db);
  }

  static Future<void> _createTables(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS Gym (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL DEFAULT '',
        orderIndex INTEGER NOT NULL DEFAULT 0,
        platesOffKg TEXT NOT NULL DEFAULT '15', -- many gyms have no 15 kg
        platesOffLb TEXT NOT NULL DEFAULT '',
        dumbbellsKg TEXT NOT NULL DEFAULT '',
        dumbbellsLb TEXT NOT NULL DEFAULT ''
      )
    ''');
    // Only the machines that differ from the usual.
    await db.execute('''
      CREATE TABLE IF NOT EXISTS GymMachine (
        gymId TEXT NOT NULL,
        exerciseSlug TEXT NOT NULL,
        loadsPlates INTEGER NOT NULL,
        PRIMARY KEY (gymId, exerciseSlug),
        FOREIGN KEY (gymId) REFERENCES Gym (id) ON DELETE CASCADE,
        FOREIGN KEY (exerciseSlug) REFERENCES Exercise (slug) ON DELETE CASCADE
      )
    ''');
  }

  static Future<void> _takeOverGym(DatabaseExecutor db) async {
    const columns = 'platesOffKg, platesOffLb, dumbbellsKg, dumbbellsLb';
    await db.rawInsert(
      'INSERT INTO Gym (id, $columns) '
      'SELECT ?, $columns FROM UserData ORDER BY rowid LIMIT 1',
      [Gym.onlyId],
    );
    // Without a profile it starts with the usual settings.
    await db.insert('Gym', {
      'id': Gym.onlyId,
    }, conflictAlgorithm: ConflictAlgorithm.ignore);
  }

  static Future<void> _takeOverSwitches(DatabaseExecutor db) async {
    const slugs = BundledExercises.plateMachines;
    final places = List.filled(slugs.length, '?').join(', ');
    await db.rawInsert(
      'INSERT INTO GymMachine (gymId, exerciseSlug, loadsPlates) '
      'SELECT ?, slug, loadsPlates = 1 FROM Exercise WHERE (loadsPlates = 1) '
      '!= (IFNULL(isCustom, 0) = 0 AND slug IN ($places))',
      [Gym.onlyId, ...slugs],
    );
  }
}
