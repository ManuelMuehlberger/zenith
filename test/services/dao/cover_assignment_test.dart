import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/models/workout.dart';
import 'package:zenith/models/workout_template.dart';
import 'package:zenith/services/dao/cover_assignment.dart';
import 'package:zenith/services/dao/workout_dao.dart';
import 'package:zenith/services/dao/workout_template_dao.dart';
import 'package:zenith/services/database_helper.dart';

import '../../helpers/test_database.dart';

void main() {
  useTestDatabase();

  final templates = WorkoutTemplateDao();
  final workouts = WorkoutDao();

  Future<String> coverOf(String table, String id) async {
    final db = await DatabaseHelper().database;
    final row = (await db.query(
      table,
      where: 'id = ?',
      whereArgs: [id],
    )).single;
    return '${row['coverStyle']} ${row['coverColor']}';
  }

  Future<WorkoutTemplate> template(String name) async {
    final template = WorkoutTemplate(name: name);
    await templates.insert(template);
    return template;
  }

  Workout session(String name, {String? templateId, int day = 1}) => Workout(
    name: name,
    templateId: templateId,
    status: WorkoutStatus.inProgress,
    startedAt: DateTime(2026, 1, day),
  );

  test('new templates take the next cover', () async {
    final covers = [
      for (var i = 0; i < 6; i++)
        await coverOf('WorkoutTemplate', (await template('$i')).id),
    ];

    expect(covers, [
      'mosaic orange',
      'horizon peach',
      'rings steel',
      'bloom night',
      'thread white',
      'braid orange',
    ]);
  });

  test('the cover of a place in the list can be told', () async {
    for (var i = 0; i < 6; i++) {
      final cover = CoverAssignment.rotation(i);
      expect(
        await coverOf('WorkoutTemplate', (await template('$i')).id),
        '${cover.style} ${cover.color}',
      );
    }
  });

  test('a given cover is kept, also by an update without one', () async {
    final chosen = WorkoutTemplate(
      name: 'Push',
      coverStyle: 'bloom',
      coverColor: 'white',
    );
    await templates.insert(chosen);

    await templates.update(WorkoutTemplate(id: chosen.id, name: 'New'));

    expect(await coverOf('WorkoutTemplate', chosen.id), 'bloom white');
  });

  test('a started workout copies the cover of its template', () async {
    await template('Pull');
    final push = await template('Push');
    final started = session('Push', templateId: push.id);

    await workouts.saveWithExercises(started);
    // The session in memory has no cover. Saving it again keeps the stored one.
    await workouts.updateWorkout(
      started.copyWith(status: WorkoutStatus.completed),
    );

    expect(await coverOf('Workout', started.id), 'horizon peach');
  });

  test('workouts without a template share a cover by name', () async {
    await template('Push');
    final first = session('Free Workout');
    final other = session('Run', day: 2);
    final again = session('Free Workout', day: 3);
    final repeated = session('Run', templateId: other.id, day: 4);

    await workouts.insert(first);
    await workouts.insert(other);
    await workouts.saveWithExercises(again);
    await workouts.saveWithExercises(repeated);

    expect(await coverOf('Workout', first.id), 'horizon peach');
    expect(await coverOf('Workout', other.id), 'rings steel');
    expect(await coverOf('Workout', again.id), 'horizon peach');
    expect(await coverOf('Workout', repeated.id), 'rings steel');
  });
}
