import 'package:sqflite/sqflite.dart';

/// Makes a database of today into one of version 29, where the plates and
/// dumbbells were in the columns of UserData and the switch of a machine in the
/// column of Exercise. Those columns are still there, the gym tables are not.
Future<void> backToVersion29(Database db) async {
  await db.execute('DROP TABLE GymMachine');
  await db.execute('DROP TABLE Gym');
  await db.setVersion(29);
}

/// A profile with its own plates and dumbbells, and switches that differ from
/// the usual, as version 29 stored them: off for the bundled leg press, on for
/// the bundled leg extension, on for the own sled, also for a deleted one. The
/// own rope and every other exercise are as usual.
Future<void> fillVersion29(Database db, {bool withProfile = true}) async {
  if (withProfile) {
    await db.insert('UserData', {
      'id': 'me',
      'name': 'Alex',
      'createdAt': '2026-01-01T00:00:00.000',
      'platesOffKg': '25,1.25',
      'platesOffLb': '35',
      'dumbbellsKg': '1,2,50,28.5',
      'dumbbellsLb': '5,10,120',
    });
  }
  for (final (slug, plates, deleted) in const [
    ('custom-sled', 1, 0),
    ('custom-old-sled', 1, 1),
    ('custom-rope', 0, 0),
  ]) {
    await db.insert('Exercise', {
      'slug': slug,
      'name': slug,
      'primaryMuscleGroup': 'quads',
      'equipment': 'Machine',
      'image': '',
      'isCustom': 1,
      'isArchived': deleted,
      'loadsPlates': plates,
    });
  }
  for (final (slug, plates) in const [('leg-press', 0), ('leg-extension', 1)]) {
    await db.update(
      'Exercise',
      {'loadsPlates': plates},
      where: 'slug = ?',
      whereArgs: [slug],
    );
  }
}

/// The switches that [fillVersion29] has to end up with in the gym.
const switchesOfVersion29 = {
  'custom-sled': 1,
  'custom-old-sled': 1,
  'leg-press': 0,
  'leg-extension': 1,
};

/// Makes a database of today into one of version 30, whose gym had no highest
/// level.
Future<void> backToVersion30(Database db) async {
  await db.execute('ALTER TABLE Gym DROP COLUMN highestLevel');
  await db.setVersion(30);
}
