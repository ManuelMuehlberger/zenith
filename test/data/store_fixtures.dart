import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/data/real_stores.dart';
import 'package:zenith/domain/exercise.dart';
import 'package:zenith/domain/plan.dart';
import 'package:zenith/domain/profile.dart';
import 'package:zenith/domain/session.dart';
import 'package:zenith/models/workout.dart';
import 'package:zenith/models/workout_exercise.dart';
import 'package:zenith/services/dao/workout_dao.dart';
import 'package:zenith/services/database_helper.dart';
import 'package:zenith/services/export_import_service.dart';
import 'package:zenith/services/workout_session_service.dart';

import '../helpers/test_database.dart';

/// The clock of [openStores].
DateTime testTime = DateTime(2026, 12, 22, 18);

/// The real stores on an empty test database. Call after [useTestDatabase].
Future<RealStores> openStores({ExportImportService? backupService}) async {
  testTime = DateTime(2026, 12, 22, 18);
  final sessions = WorkoutSessionService.instance
    ..notificationService = FakeNotifications();
  // The service outlives the database of a single test.
  await sessions.clearActiveSession();
  final stores = realStores(now: () => testTime, backupService: backupService);
  addTearDown(stores.dispose);
  await stores.load();
  return stores;
}

/// A second start of the app on the same database.
Future<RealStores> restart() async {
  final stores = realStores(now: () => testTime);
  addTearDown(stores.dispose);
  await stores.load();
  return stores;
}

Future<void> saveProfile(RealStores stores, {Profile? profile}) =>
    stores.profile.save(profile ?? const Profile(name: 'Alex'));

ExerciseInfo bundled(RealStores stores, String slug) =>
    stores.exercises.byId(slug)!;

/// A stored plan with three sets of 8 for each exercise.
Future<WorkoutPlan> savedPlan(
  RealStores stores,
  String name, {
  List<String> slugs = const ['bench-press'],
  String? folderId,
}) async {
  final draft = stores.plans.draftPlan(folderId: folderId);
  await stores.plans.savePlan(
    WorkoutPlan(
      id: draft.id,
      name: name,
      style: draft.style,
      color: draft.color,
      folderId: folderId,
      exercises: [
        for (final slug in slugs)
          stores.plans.plannedFor(bundled(stores, slug)),
      ],
    ),
  );
  return stores.plans.plans.firstWhere((plan) => plan.id == draft.id);
}

/// Runs one workout through the session store, one set per exercise.
Future<String> finishWorkout(
  RealStores stores,
  WorkoutPlan plan, {
  int reps = 8,
  double kg = 60,
}) async {
  await stores.session.start(plan);
  for (final exercise in stores.session.current!.exercises) {
    await stores.session.logSet(
      exercise.id,
      SetEntry.strength(reps: reps, kg: kg),
    );
  }
  final done = await stores.session.finish(const FinishDetails(minutes: 45));
  return done.id;
}

/// A completed one hour workout written directly, as older versions did.
Future<void> writeWorkout(
  RealStores stores,
  String id,
  DateTime start, {
  String? templateId,
  List<WorkoutExercise>? exercises,
}) async {
  await WorkoutDao().saveWithExercises(
    completedWorkout(
      start,
      id: id,
      name: id,
      exercises:
          exercises ??
          [
            exerciseWith([done(8, 60), unticked(8, 60)], workoutId: id),
          ],
    ).copyWith(status: WorkoutStatus.completed, templateId: templateId),
  );
  await stores.load();
}

/// Every row of the tables that hold workouts and plans, with its place.
Future<Map<String, List<Map<String, Object?>>>> allRows() async {
  final db = await DatabaseHelper().database;
  return {
    for (final table in [
      'Workout',
      'WorkoutExercise',
      'WorkoutSet',
      'WorkoutTemplate',
      'WorkoutFolder',
      'WorkoutAchievement',
    ])
      table: await db.rawQuery(
        'SELECT rowid AS position, * FROM $table ORDER BY rowid',
      ),
  };
}
