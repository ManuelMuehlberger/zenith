import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/annotations.dart';
import 'package:mockito/mockito.dart';
import 'package:zenith/models/workout.dart';
import 'package:zenith/models/workout_achievement.dart';
import 'package:zenith/models/workout_exercise.dart';
import 'package:zenith/models/workout_set.dart';
import 'package:zenith/services/dao/workout_achievement_dao.dart';
import 'package:zenith/services/dao/workout_dao.dart';
import 'package:zenith/services/dao/workout_exercise_dao.dart';
import 'package:zenith/services/dao/workout_set_dao.dart';
import 'package:zenith/services/workout_achievement_service.dart';
import 'package:zenith/services/workout_service.dart';

// Generate mocks
@GenerateMocks([WorkoutDao, WorkoutExerciseDao, WorkoutSetDao])
import 'workout_service_test.mocks.dart';

class FakeWorkoutAchievementDao extends WorkoutAchievementDao {
  Map<String, List<WorkoutAchievement>> achievementsByWorkoutId = {};
  final List<String> replacedWorkoutIds = [];

  @override
  Future<Map<String, List<WorkoutAchievement>>> getAchievementsByWorkoutIds(
    List<String> workoutIds,
  ) async {
    return {
      for (final id in workoutIds)
        if (achievementsByWorkoutId[id] != null)
          id: achievementsByWorkoutId[id]!,
    };
  }

  @override
  Future<int> deleteAchievementsByWorkoutId(String workoutId) async {
    achievementsByWorkoutId.remove(workoutId);
    return 1;
  }

  @override
  Future<void> replaceAchievementsForWorkout(
    String workoutId,
    List<WorkoutAchievement> achievements,
  ) async {
    replacedWorkoutIds.add(workoutId);
    achievementsByWorkoutId[workoutId] = List<WorkoutAchievement>.from(
      achievements,
    );
  }
}

class FakeWorkoutAchievementService extends WorkoutAchievementService {
  FakeWorkoutAchievementService();

  final Map<String, List<String>> historyIdsByWorkoutId = {};

  @override
  Future<List<WorkoutAchievement>> evaluateForWorkout(
    Workout workout, {
    required Iterable<Workout> history,
    DateTime? earnedAt,
  }) async {
    historyIdsByWorkoutId[workout.id] = history
        .map((entry) => entry.id)
        .toList();
    return [
      WorkoutAchievement(
        workoutId: workout.id,
        ruleId: 'debug-rule',
        type: WorkoutAchievementType.firstWorkout,
        title: 'Debug Award',
        reason: 'Awarded for ${workout.name}',
        earnedAt: earnedAt ?? workout.completedAt ?? DateTime(2024),
        metrics: {'historyCount': history.length},
      ),
    ];
  }
}

void main() {
  group('WorkoutService Tests', () {
    late WorkoutService workoutService;
    late MockWorkoutDao mockWorkoutDao;
    late FakeWorkoutAchievementDao fakeWorkoutAchievementDao;
    late FakeWorkoutAchievementService fakeWorkoutAchievementService;
    late MockWorkoutExerciseDao mockWorkoutExerciseDao;
    late MockWorkoutSetDao mockWorkoutSetDao;

    setUp(() {
      // Create mocks
      mockWorkoutDao = MockWorkoutDao();
      fakeWorkoutAchievementDao = FakeWorkoutAchievementDao();
      fakeWorkoutAchievementService = FakeWorkoutAchievementService();
      mockWorkoutExerciseDao = MockWorkoutExerciseDao();
      mockWorkoutSetDao = MockWorkoutSetDao();

      // Get the singleton instance
      workoutService = WorkoutService.instance;

      // Reset the service state for each test
      workoutService.workouts.clear();

      // Inject mocks by overriding the DAO instances in the service
      workoutService.workoutDao = mockWorkoutDao;
      workoutService.workoutAchievementDao = fakeWorkoutAchievementDao;
      workoutService.workoutAchievementService = fakeWorkoutAchievementService;
      workoutService.workoutExerciseDao = mockWorkoutExerciseDao;
      workoutService.workoutSetDao = mockWorkoutSetDao;
    });

    test('should initialize workout service', () {
      expect(workoutService, isNotNull);
    });

    test('should be a singleton', () {
      final service1 = WorkoutService();
      final service2 = WorkoutService();
      expect(service1, same(service2));
      expect(service1, same(WorkoutService.instance));
    });

    group('loadData', () {
      test('should load workouts successfully', () async {
        // Arrange
        final mockWorkouts = [
          Workout(
            id: 'workout1',
            name: 'Push Day',
            exercises: [],
            status: WorkoutStatus.inProgress,
          ),
        ];

        final mockExercises = [
          WorkoutExercise(
            id: 'exercise1',
            workoutId: 'workout1',
            exerciseSlug: 'bench-press',
            sets: [],
          ),
        ];

        final mockSets = [
          WorkoutSet(
            id: 'set1',
            workoutExerciseId: 'exercise1',
            setIndex: 0,
            targetReps: 10,
            targetWeight: 100.0,
          ),
        ];

        // Mock DAO calls
        when(
          mockWorkoutDao.getAllWorkouts(),
        ).thenAnswer((_) async => mockWorkouts);
        when(
          mockWorkoutExerciseDao.getWorkoutExercisesByWorkoutIds(['workout1']),
        ).thenAnswer((_) async => mockExercises);
        when(
          mockWorkoutSetDao.getWorkoutSetsByWorkoutExerciseIds(['exercise1']),
        ).thenAnswer((_) async => mockSets);

        // Act
        await workoutService.loadData();

        // Assert
        expect(workoutService.workouts.length, 1);
        expect(workoutService.workouts.first.exercises.length, 1);
        expect(workoutService.workouts.first.exercises.first.sets.length, 1);
      });

      test(
        'rebuildAchievementsForCompletedWorkouts processes history chronologically',
        () async {
          final oldest = Workout(
            id: 'oldest',
            name: 'Oldest',
            exercises: const [],
            status: WorkoutStatus.completed,
            startedAt: DateTime(2024, 1, 1, 9),
            completedAt: DateTime(2024, 1, 1, 10),
          );
          final middle = Workout(
            id: 'middle',
            name: 'Middle',
            exercises: const [],
            status: WorkoutStatus.completed,
            startedAt: DateTime(2024, 2, 1, 9),
            completedAt: DateTime(2024, 2, 1, 10),
          );
          final latest = Workout(
            id: 'latest',
            name: 'Latest',
            exercises: const [],
            status: WorkoutStatus.completed,
            startedAt: DateTime(2024, 3, 1, 9),
            completedAt: DateTime(2024, 3, 1, 10),
          );

          when(
            mockWorkoutDao.getAllWorkouts(),
          ).thenAnswer((_) async => [latest, oldest, middle]);
          when(
            mockWorkoutExerciseDao.getWorkoutExercisesByWorkoutIds([
              'latest',
              'oldest',
              'middle',
            ]),
          ).thenAnswer((_) async => []);
          when(
            mockWorkoutSetDao.getWorkoutSetsByWorkoutExerciseIds([]),
          ).thenAnswer((_) async => []);

          final rebuiltCount = await workoutService
              .rebuildAchievementsForCompletedWorkouts();

          expect(rebuiltCount, 3);
          expect(fakeWorkoutAchievementDao.replacedWorkoutIds, [
            'oldest',
            'middle',
            'latest',
          ]);
          expect(
            fakeWorkoutAchievementService.historyIdsByWorkoutId['oldest'],
            isEmpty,
          );
          expect(
            fakeWorkoutAchievementService.historyIdsByWorkoutId['middle'],
            ['oldest'],
          );
          expect(
            fakeWorkoutAchievementService.historyIdsByWorkoutId['latest'],
            ['oldest', 'middle'],
          );
        },
      );

      test(
        'should stop loading related data when there are no workouts',
        () async {
          when(mockWorkoutDao.getAllWorkouts()).thenAnswer((_) async => []);

          await workoutService.loadData();

          expect(workoutService.workouts, isEmpty);
          verify(mockWorkoutDao.getAllWorkouts()).called(1);
          verifyNever(
            mockWorkoutExerciseDao.getWorkoutExercisesByWorkoutIds(any),
          );
          verifyNever(
            mockWorkoutSetDao.getWorkoutSetsByWorkoutExerciseIds(any),
          );
        },
      );

      test(
        'should ignore orphaned exercises and default missing sets to empty',
        () async {
          final workouts = [
            Workout(
              id: 'workout1',
              name: 'Push Day',
              exercises: const [],
              status: WorkoutStatus.inProgress,
            ),
            Workout(
              id: 'workout2',
              name: 'Pull Day',
              exercises: const [],
              status: WorkoutStatus.inProgress,
            ),
          ];
          final exercises = [
            WorkoutExercise(
              id: 'exercise1',
              workoutId: 'workout1',
              exerciseSlug: 'bench-press',
              sets: const [],
            ),
            WorkoutExercise(
              id: 'orphan',
              workoutTemplateId: 'template1',
              exerciseSlug: 'squat',
              sets: const [],
            ),
          ];

          when(
            mockWorkoutDao.getAllWorkouts(),
          ).thenAnswer((_) async => workouts);
          when(
            mockWorkoutExerciseDao.getWorkoutExercisesByWorkoutIds([
              'workout1',
              'workout2',
            ]),
          ).thenAnswer((_) async => exercises);
          when(
            mockWorkoutSetDao.getWorkoutSetsByWorkoutExerciseIds([
              'exercise1',
              'orphan',
            ]),
          ).thenAnswer((_) async => []);

          await workoutService.loadData();

          expect(workoutService.workouts[0].exercises, hasLength(1));
          expect(
            workoutService.workouts[0].exercises.single.exerciseSlug,
            'bench-press',
          );
          expect(workoutService.workouts[0].exercises.single.sets, isEmpty);
          expect(workoutService.workouts[1].exercises, isEmpty);
        },
      );

      test('should return workouts sorted by startedAt desc', () async {
        final past = Workout(
          id: 'past',
          name: 'Past',
          exercises: const [],
          status: WorkoutStatus.completed,
          startedAt: DateTime(2020, 1, 1),
        );
        final future = Workout(
          id: 'future',
          name: 'Future',
          exercises: const [],
          status: WorkoutStatus.completed,
          startedAt: DateTime(2030, 1, 1),
        );
        final noDate = Workout(
          id: 'no-date',
          name: 'No Date',
          exercises: const [],
          status: WorkoutStatus.completed,
        );

        when(
          mockWorkoutDao.getAllWorkouts(),
        ).thenAnswer((_) async => [past, noDate, future]);
        when(
          mockWorkoutExerciseDao.getWorkoutExercisesByWorkoutIds([
            'past',
            'no-date',
            'future',
          ]),
        ).thenAnswer((_) async => []);
        when(
          mockWorkoutSetDao.getWorkoutSetsByWorkoutExerciseIds([]),
        ).thenAnswer((_) async => []);

        final workouts = await workoutService.getWorkoutsSortedByStartedAt();

        expect(workouts.map((w) => w.id).toList(), [
          'future',
          'past',
          'no-date',
        ]);
      });

      test('should filter workouts for a date', () async {
        final w1 = Workout(
          id: 'a',
          name: 'A',
          exercises: const [],
          status: WorkoutStatus.completed,
          startedAt: DateTime(2023, 5, 10, 8),
        );
        final w2 = Workout(
          id: 'b',
          name: 'B',
          exercises: const [],
          status: WorkoutStatus.completed,
          startedAt: DateTime(2023, 5, 10, 18),
        );
        final w3 = Workout(
          id: 'c',
          name: 'C',
          exercises: const [],
          status: WorkoutStatus.completed,
          startedAt: DateTime(2023, 5, 11),
        );

        when(
          mockWorkoutDao.getAllWorkouts(),
        ).thenAnswer((_) async => [w1, w2, w3]);
        when(
          mockWorkoutExerciseDao.getWorkoutExercisesByWorkoutIds([
            'a',
            'b',
            'c',
          ]),
        ).thenAnswer((_) async => []);
        when(
          mockWorkoutSetDao.getWorkoutSetsByWorkoutExerciseIds([]),
        ).thenAnswer((_) async => []);

        final workouts = await workoutService.getWorkoutsForDate(
          DateTime(2023, 5, 10),
        );

        expect(workouts.map((w) => w.id).toList(), ['b', 'a']);
      });

      test(
        'should ignore workouts without a startedAt when filtering by date',
        () async {
          final undated = Workout(
            id: 'undated',
            name: 'Undated',
            exercises: const [],
            status: WorkoutStatus.completed,
          );
          final dated = Workout(
            id: 'dated',
            name: 'Dated',
            exercises: const [],
            status: WorkoutStatus.completed,
            startedAt: DateTime(2024, 2, 3, 10),
          );

          when(
            mockWorkoutDao.getAllWorkouts(),
          ).thenAnswer((_) async => [undated, dated]);
          when(
            mockWorkoutExerciseDao.getWorkoutExercisesByWorkoutIds([
              'undated',
              'dated',
            ]),
          ).thenAnswer((_) async => []);
          when(
            mockWorkoutSetDao.getWorkoutSetsByWorkoutExerciseIds([]),
          ).thenAnswer((_) async => []);

          final workouts = await workoutService.getWorkoutsForDate(
            DateTime(2024, 2, 3),
          );

          expect(workouts.map((w) => w.id).toList(), ['dated']);
        },
      );

      test('should return sorted unique workout dates', () async {
        final d1a = Workout(
          id: 'd1a',
          name: 'D1 Morning',
          exercises: const [],
          status: WorkoutStatus.completed,
          startedAt: DateTime(2024, 1, 1, 8, 30),
        );
        final d1b = Workout(
          id: 'd1b',
          name: 'D1 Evening',
          exercises: const [],
          status: WorkoutStatus.completed,
          startedAt: DateTime(2024, 1, 1, 20),
        );
        final d2 = Workout(
          id: 'd2',
          name: 'D2',
          exercises: const [],
          status: WorkoutStatus.completed,
          startedAt: DateTime(2024, 1, 2),
        );

        when(
          mockWorkoutDao.getAllWorkouts(),
        ).thenAnswer((_) async => [d1a, d1b, d2]);
        when(
          mockWorkoutExerciseDao.getWorkoutExercisesByWorkoutIds([
            'd1a',
            'd1b',
            'd2',
          ]),
        ).thenAnswer((_) async => []);
        when(
          mockWorkoutSetDao.getWorkoutSetsByWorkoutExerciseIds([]),
        ).thenAnswer((_) async => []);

        final dates = await workoutService.getDatesWithWorkouts();

        expect(dates, [DateTime(2024, 1, 1), DateTime(2024, 1, 2)]);
      });

      test(
        'should ignore workouts without dates when collecting workout dates',
        () async {
          final undated = Workout(
            id: 'undated',
            name: 'Undated',
            exercises: const [],
            status: WorkoutStatus.completed,
          );
          final dated = Workout(
            id: 'dated',
            name: 'Dated',
            exercises: const [],
            status: WorkoutStatus.completed,
            startedAt: DateTime(2024, 3, 4, 7),
          );

          when(
            mockWorkoutDao.getAllWorkouts(),
          ).thenAnswer((_) async => [undated, dated]);
          when(
            mockWorkoutExerciseDao.getWorkoutExercisesByWorkoutIds([
              'undated',
              'dated',
            ]),
          ).thenAnswer((_) async => []);
          when(
            mockWorkoutSetDao.getWorkoutSetsByWorkoutExerciseIds([]),
          ).thenAnswer((_) async => []);

          final dates = await workoutService.getDatesWithWorkouts();

          expect(dates, [DateTime(2024, 3, 4)]);
        },
      );

      test('should handle load data errors gracefully', () async {
        // Arrange
        when(
          mockWorkoutDao.getAllWorkouts(),
        ).thenThrow(Exception('Database error'));

        // Act
        await workoutService.loadData();

        // Assert
        expect(workoutService.workouts, isEmpty);
      });
    });

    group('Workout Operations', () {
      group('deleteWorkout', () {
        test('should delete workout and associated data', () async {
          // Arrange
          final workout = Workout(
            id: 'workout1',
            name: 'Test Workout',
            exercises: [],
            status: WorkoutStatus.template,
          );
          final exercise = WorkoutExercise(
            id: 'exercise1',
            workoutId: 'workout1',
            exerciseSlug: 'bench-press',
            sets: [],
          );

          workoutService.workouts.add(workout);

          when(
            mockWorkoutExerciseDao.getWorkoutExercisesByWorkoutId('workout1'),
          ).thenAnswer((_) async => [exercise]);
          when(
            mockWorkoutSetDao.deleteWorkoutSetsByWorkoutExerciseId('exercise1'),
          ).thenAnswer((_) async => 1);
          when(
            mockWorkoutExerciseDao.deleteWorkoutExercisesByWorkoutId(
              'workout1',
            ),
          ).thenAnswer((_) async => 1);
          when(
            mockWorkoutDao.deleteWorkout('workout1'),
          ).thenAnswer((_) async => 1);

          // Act
          await workoutService.deleteWorkout('workout1');

          // Assert
          expect(workoutService.workouts, isEmpty);
          verify(
            mockWorkoutSetDao.deleteWorkoutSetsByWorkoutExerciseId('exercise1'),
          ).called(1);
          verify(
            mockWorkoutExerciseDao.deleteWorkoutExercisesByWorkoutId(
              'workout1',
            ),
          ).called(1);
          verify(mockWorkoutDao.deleteWorkout('workout1')).called(1);
        });

        test(
          'should delete all exercise sets and preserve other cached workouts',
          () async {
            final workout1 = Workout(
              id: 'workout1',
              name: 'Test Workout',
              exercises: const [],
              status: WorkoutStatus.template,
            );
            final workout2 = Workout(
              id: 'workout2',
              name: 'Keep Workout',
              exercises: const [],
              status: WorkoutStatus.template,
            );
            final exercises = [
              WorkoutExercise(
                id: 'exercise1',
                workoutId: 'workout1',
                exerciseSlug: 'bench-press',
                sets: const [],
              ),
              WorkoutExercise(
                id: 'exercise2',
                workoutId: 'workout1',
                exerciseSlug: 'squat',
                sets: const [],
              ),
            ];

            workoutService.workouts.addAll([workout1, workout2]);

            when(
              mockWorkoutExerciseDao.getWorkoutExercisesByWorkoutId('workout1'),
            ).thenAnswer((_) async => exercises);
            when(
              mockWorkoutSetDao.deleteWorkoutSetsByWorkoutExerciseId(any),
            ).thenAnswer((_) async => 1);
            when(
              mockWorkoutExerciseDao.deleteWorkoutExercisesByWorkoutId(
                'workout1',
              ),
            ).thenAnswer((_) async => 1);
            when(
              mockWorkoutDao.deleteWorkout('workout1'),
            ).thenAnswer((_) async => 1);

            await workoutService.deleteWorkout('workout1');

            expect(workoutService.workouts.map((w) => w.id), ['workout2']);
            verify(
              mockWorkoutSetDao.deleteWorkoutSetsByWorkoutExerciseId(
                'exercise1',
              ),
            ).called(1);
            verify(
              mockWorkoutSetDao.deleteWorkoutSetsByWorkoutExerciseId(
                'exercise2',
              ),
            ).called(1);
          },
        );
      });

      group('reorderExercisesInWorkout', () {
        test('should reorder exercises in workout successfully', () async {
          // Arrange
          final exercise1 = WorkoutExercise(
            id: 'exercise1',
            workoutId: 'workout1',
            exerciseSlug: 'bench-press',
            sets: [],
            orderIndex: 0,
          );
          final exercise2 = WorkoutExercise(
            id: 'exercise2',
            workoutId: 'workout1',
            exerciseSlug: 'squat',
            sets: [],
            orderIndex: 1,
          );

          final workout = Workout(
            id: 'workout1',
            name: 'Test Workout',
            exercises: [exercise1, exercise2],
            status: WorkoutStatus.template,
          );

          workoutService.workouts.add(workout);

          when(
            mockWorkoutExerciseDao.updateWorkoutExercise(any),
          ).thenAnswer((_) async => 1);
          when(mockWorkoutDao.updateWorkout(any)).thenAnswer((_) async => 1);

          // Act
          await workoutService.reorderExercisesInWorkout('workout1', 0, 1);

          // Assert
          expect(
            workoutService.workouts.first.exercises.first.exerciseSlug,
            'squat',
          );
          expect(
            workoutService.workouts.first.exercises.last.exerciseSlug,
            'bench-press',
          );
          verify(mockWorkoutExerciseDao.updateWorkoutExercise(any)).called(2);
          verify(mockWorkoutDao.updateWorkout(any)).called(1);
        });

        test('should handle workout not found', () async {
          // Act
          await workoutService.reorderExercisesInWorkout('nonexistent', 0, 1);

          // Assert
          verifyNever(mockWorkoutExerciseDao.updateWorkoutExercise(any));
          verifyNever(mockWorkoutDao.updateWorkout(any));
        });

        test('should ignore invalid exercise reorder indices', () async {
          final workout = Workout(
            id: 'workout1',
            name: 'Test Workout',
            exercises: [
              WorkoutExercise(
                id: 'exercise1',
                workoutId: 'workout1',
                exerciseSlug: 'bench-press',
                sets: const [],
              ),
            ],
            status: WorkoutStatus.template,
          );
          workoutService.workouts.add(workout);

          await workoutService.reorderExercisesInWorkout('workout1', 0, 2);

          verifyNever(mockWorkoutExerciseDao.updateWorkoutExercise(any));
          verifyNever(mockWorkoutDao.updateWorkout(any));
        });
      });
    });

    group('Helper Methods', () {
      group('getWorkoutsInFolder', () {
        test('should return workouts in a folder sorted by orderIndex', () {
          workoutService.workouts.addAll([
            Workout(
              id: 'root',
              name: 'Root Workout',
              exercises: const [],
              orderIndex: 5,
              status: WorkoutStatus.template,
            ),
            Workout(
              id: 'second',
              name: 'Second Workout',
              exercises: const [],
              folderId: 'folder1',
              orderIndex: 1,
              status: WorkoutStatus.template,
            ),
            Workout(
              id: 'first',
              name: 'First Workout',
              exercises: const [],
              folderId: 'folder1',
              orderIndex: 0,
              status: WorkoutStatus.template,
            ),
          ]);

          expect(
            workoutService
                .getWorkoutsInFolder('folder1')
                .map((w) => w.id)
                .toList(),
            ['first', 'second'],
          );
        });
      });

      group('getWorkoutById', () {
        test('should return workout when found', () {
          // Arrange
          final workout = Workout(
            id: 'workout1',
            name: 'Test Workout',
            exercises: [],
            status: WorkoutStatus.template,
          );
          workoutService.workouts.add(workout);

          // Act
          final result = workoutService.getWorkoutById('workout1');

          // Assert
          expect(result, isNotNull);
          expect(result!.id, 'workout1');
        });

        test('should return null when not found', () {
          // Act
          final result = workoutService.getWorkoutById('nonexistent');

          // Assert
          expect(result, isNull);
        });
      });

      group('clearUserWorkouts', () {
        test('should clear all user workouts', () async {
          // Arrange
          final workout = Workout(
            id: 'workout1',
            name: 'Test Workout',
            exercises: [],
            status: WorkoutStatus.inProgress,
          );

          workoutService.workouts.add(workout);

          when(
            mockWorkoutSetDao.deleteWorkoutSetsByWorkoutExerciseId(any),
          ).thenAnswer((_) async => 1);
          when(
            mockWorkoutExerciseDao.deleteWorkoutExercisesByWorkoutId(any),
          ).thenAnswer((_) async => 1);
          when(mockWorkoutDao.deleteWorkout(any)).thenAnswer((_) async => 1);

          // Act
          await workoutService.clearUserWorkouts();

          // Assert
          expect(workoutService.workouts, isEmpty);
        });
      });
    });
  });
}
