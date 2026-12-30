import 'package:sqflite/sqflite.dart';

import '../../models/gym.dart';
import '../bundled_exercises.dart';

/// The gym the app is used in: its plates and dumbbells, and which machines
/// take plates there.
// policy: allow-public-api the only reader and writer of the gym tables.
class GymDao {
  const GymDao();

  /// Whether [slug] takes plates where nothing else is said.
  static bool usuallyTakesPlates(String slug, {required bool isOwn}) =>
      !isOwn && BundledExercises.plateMachines.contains(slug);

  /// The settings of the gym, the usual ones if none are stored.
  Future<Gym> read(DatabaseExecutor db) async {
    final rows = await db.query('Gym', orderBy: 'orderIndex, rowid', limit: 1);
    return rows.isEmpty ? Gym() : Gym.fromMap(rows.first);
  }

  Future<void> write(DatabaseExecutor db, Gym gym) async {
    final updated = await db.update(
      'Gym',
      gym.toMap(),
      where: 'id = ?',
      whereArgs: [gym.id],
    );
    if (updated == 0) await db.insert('Gym', gym.toMap());
  }

  /// The machines of the gym that differ from the usual, by exercise.
  Future<Map<String, bool>> switches(DatabaseExecutor db) async {
    final rows = await db.query(
      'GymMachine',
      where: 'gymId = ?',
      whereArgs: [(await read(db)).id],
    );
    return {
      for (final row in rows)
        row['exerciseSlug']! as String: row['loadsPlates'] == 1,
    };
  }

  /// Stores whether [slug] takes plates, as a row only where that differs from
  /// the usual.
  Future<void> setSwitch(
    DatabaseExecutor db,
    String slug, {
    required bool loadsPlates,
  }) async {
    final exercise = await db.query(
      'Exercise',
      columns: ['isCustom'],
      where: 'slug = ?',
      whereArgs: [slug],
    );
    if (exercise.isEmpty) return;
    final gymId = (await read(db)).id;
    final isOwn = exercise.single['isCustom'] == 1;
    if (loadsPlates == usuallyTakesPlates(slug, isOwn: isOwn)) {
      await db.delete(
        'GymMachine',
        where: 'gymId = ? AND exerciseSlug = ?',
        whereArgs: [gymId, slug],
      );
      return;
    }
    await db.insert('GymMachine', {
      'gymId': gymId,
      'exerciseSlug': slug,
      'loadsPlates': loadsPlates ? 1 : 0,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }
}
