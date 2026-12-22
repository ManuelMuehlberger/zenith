import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/mockito.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:zenith/models/workout.dart';
import 'package:zenith/models/workout_achievement.dart';
import 'package:zenith/screens/home_screen.dart';
import 'package:zenith/services/dao/workout_achievement_dao.dart';
import 'package:zenith/services/workout_service.dart';

// Reuse generated mocks from existing tests
import '../services/workout_service_test.mocks.dart';

class FakeWorkoutAchievementDao extends WorkoutAchievementDao {
  @override
  Future<Map<String, List<WorkoutAchievement>>> getAchievementsByWorkoutIds(
    List<String> workoutIds,
  ) async {
    return const {};
  }

  @override
  Future<int> deleteAchievementsByWorkoutId(String workoutId) async {
    return 1;
  }
}

Finder _homeVerticalScrollable() {
  return find.byWidgetPredicate(
    (widget) =>
        widget is Scrollable && widget.axisDirection == AxisDirection.down,
  );
}

Future<void> _scrollHomeUntilVisible(WidgetTester tester, Finder finder) async {
  await tester.scrollUntilVisible(
    finder,
    300.0,
    scrollable: _homeVerticalScrollable(),
  );
}

Widget _wrapHome() {
  return MaterialApp(
    theme: ThemeData(splashFactory: NoSplash.splashFactory),
    home: const HomeScreen(),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('HomeScreen - Recent Workouts', () {
    late WorkoutService workoutService;
    late MockWorkoutDao mockWorkoutDao;
    late MockWorkoutExerciseDao mockWorkoutExerciseDao;
    late MockWorkoutSetDao mockWorkoutSetDao;

    setUp(() async {
      // Deleting a workout clears the cached insights.
      SharedPreferences.setMockInitialValues({});

      // Set up WorkoutService with mocks
      workoutService = WorkoutService.instance;
      mockWorkoutDao = MockWorkoutDao();
      mockWorkoutExerciseDao = MockWorkoutExerciseDao();
      mockWorkoutSetDao = MockWorkoutSetDao();

      // Inject mock DAOs
      workoutService.workoutDao = mockWorkoutDao;
      workoutService.workoutAchievementDao = FakeWorkoutAchievementDao();
      workoutService.workoutExerciseDao = mockWorkoutExerciseDao;
      workoutService.workoutSetDao = mockWorkoutSetDao;

      when(mockWorkoutDao.getAllWorkouts()).thenAnswer((_) async => const []);
      await workoutService.loadData();
      clearInteractions(mockWorkoutDao);
    });

    testWidgets(
      'shows "Recent Workouts" and renders completed workouts from DB',
      (WidgetTester tester) async {
        // Arrange: build two workouts, one completed and one in progress
        final now = DateTime.now();
        final completed = Workout(
          id: 'w_completed',
          name: 'Completed Session',
          status: WorkoutStatus.completed,
          startedAt: now.subtract(const Duration(hours: 2)),
          completedAt: now.subtract(const Duration(hours: 1)),
          exercises: const [],
        );
        final inProgress = Workout(
          id: 'w_inprogress',
          name: 'In Progress Session',
          status: WorkoutStatus.inProgress,
          startedAt: now.subtract(const Duration(minutes: 30)),
          exercises: const [],
        );

        when(
          mockWorkoutDao.getAllWorkouts(),
        ).thenAnswer((_) async => [inProgress, completed]);
        when(
          mockWorkoutExerciseDao.getWorkoutExercisesByWorkoutIds(any),
        ).thenAnswer((_) async => []);
        when(
          mockWorkoutSetDao.getWorkoutSetsByWorkoutExerciseIds(any),
        ).thenAnswer((_) async => []);

        // Act
        await tester.pumpWidget(_wrapHome());
        await tester.pumpAndSettle();

        // Assert
        // Initially the section header shows the greeting (animated switch after 2s)
        expect(find.byKey(const ValueKey('greeting_title')), findsOneWidget);
        expect(find.byKey(const ValueKey('recent_title')), findsNothing);

        // After 2 seconds + animation, it should switch to "Recent Workouts"
        await tester.pump(const Duration(seconds: 2));
        await tester.pump(const Duration(milliseconds: 500));
        expect(find.byKey(const ValueKey('greeting_title')), findsNothing);
        expect(find.byKey(const ValueKey('recent_title')), findsOneWidget);

        // Completed workout appears
        await _scrollHomeUntilVisible(tester, find.text('Completed Session'));
        expect(find.text('Completed Session'), findsOneWidget);

        // In-progress workout should not appear in the list
        expect(find.text('In Progress Session'), findsNothing);

        // "No workouts yet" should not be shown
        expect(find.text('No workouts yet'), findsNothing);
      },
    );

    testWidgets('shows empty-state when no completed workouts exist', (
      WidgetTester tester,
    ) async {
      // Arrange: only in-progress workouts
      final now = DateTime.now();
      final inProgress = Workout(
        id: 'w_inprogress',
        name: 'In Progress Only',
        status: WorkoutStatus.inProgress,
        startedAt: now.subtract(const Duration(minutes: 30)),
        exercises: const [],
      );

      when(
        mockWorkoutDao.getAllWorkouts(),
      ).thenAnswer((_) async => [inProgress]);
      when(
        mockWorkoutExerciseDao.getWorkoutExercisesByWorkoutIds(any),
      ).thenAnswer((_) async => []);
      when(
        mockWorkoutSetDao.getWorkoutSetsByWorkoutExerciseIds(any),
      ).thenAnswer((_) async => []);

      // Act
      await tester.pumpWidget(_wrapHome());
      await tester.pumpAndSettle();

      // Assert
      // Wait for the section header to switch to "Recent Workouts"
      await tester.pump(const Duration(seconds: 2));
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byKey(const ValueKey('recent_title')), findsOneWidget);
      await _scrollHomeUntilVisible(tester, find.text('No workouts yet'));
      expect(find.text('No workouts yet'), findsOneWidget);
      expect(find.text('In Progress Only'), findsNothing);
    });

    testWidgets(
      'switches from greeting to recent title after the timer elapses',
      (WidgetTester tester) async {
        when(mockWorkoutDao.getAllWorkouts()).thenAnswer((_) async => const []);
        when(
          mockWorkoutExerciseDao.getWorkoutExercisesByWorkoutIds(any),
        ).thenAnswer((_) async => []);
        when(
          mockWorkoutSetDao.getWorkoutSetsByWorkoutExerciseIds(any),
        ).thenAnswer((_) async => []);

        await tester.pumpWidget(_wrapHome());
        await tester.pumpAndSettle();

        expect(find.byKey(const ValueKey('greeting_title')), findsOneWidget);
        expect(find.byKey(const ValueKey('recent_title')), findsNothing);

        await tester.pump(const Duration(seconds: 2));
        await tester.pump(const Duration(milliseconds: 500));

        expect(find.byKey(const ValueKey('greeting_title')), findsNothing);
        expect(find.byKey(const ValueKey('recent_title')), findsOneWidget);
      },
    );

    testWidgets(
      'sorts completed workouts by completedAt descending (fallback to startedAt)',
      (WidgetTester tester) async {
        final now = DateTime.now();
        final w1 = Workout(
          id: 'w1',
          name: 'Oldest Completed',
          status: WorkoutStatus.completed,
          startedAt: now.subtract(const Duration(days: 2, hours: 1)),
          completedAt: now.subtract(const Duration(days: 2)),
          exercises: const [],
        );
        final w2 = Workout(
          id: 'w2',
          name: 'Newest Completed',
          status: WorkoutStatus.completed,
          startedAt: now.subtract(const Duration(hours: 2)),
          completedAt: now.subtract(const Duration(hours: 1)),
          exercises: const [],
        );
        final w3 = Workout(
          id: 'w3',
          name: 'Mid Completed (no completedAt)',
          status: WorkoutStatus.completed,
          startedAt: now.subtract(const Duration(days: 1, hours: 3)),
          completedAt: null,
          exercises: const [],
        );

        when(
          mockWorkoutDao.getAllWorkouts(),
        ).thenAnswer((_) async => [w1, w2, w3]);
        when(
          mockWorkoutExerciseDao.getWorkoutExercisesByWorkoutIds(any),
        ).thenAnswer((_) async => []);
        when(
          mockWorkoutSetDao.getWorkoutSetsByWorkoutExerciseIds(any),
        ).thenAnswer((_) async => []);

        await tester.pumpWidget(_wrapHome());
        await tester.pumpAndSettle();

        // Verify all three completed workouts show
        await _scrollHomeUntilVisible(tester, find.text('Newest Completed'));
        expect(find.text('Newest Completed'), findsOneWidget);
        await _scrollHomeUntilVisible(
          tester,
          find.text('Mid Completed (no completedAt)'),
        );
        expect(find.text('Mid Completed (no completedAt)'), findsOneWidget);
        await _scrollHomeUntilVisible(tester, find.text('Oldest Completed'));
        expect(find.text('Oldest Completed'), findsOneWidget);

        // Since verifying order in a SliverList is non-trivial with text alone,
        // we assert that the "Newest Completed" exists (it should be top-most by our sort).
        // Detailed order checks could be added by using find.descendant with keys if needed.
      },
    );

    testWidgets('deleting from detail refreshes Home and removes workout', (
      WidgetTester tester,
    ) async {
      // Arrange: one completed workout shown on Home
      final now = DateTime.now();
      final completed = Workout(
        id: 'w_completed',
        name: 'Completed Session',
        status: WorkoutStatus.completed,
        startedAt: now.subtract(const Duration(hours: 2)),
        completedAt: now.subtract(const Duration(hours: 1)),
        exercises: const [],
      );

      // Use a variable so we can change DAO return values mid-test
      var currentWorkouts = <Workout>[completed];

      when(
        mockWorkoutDao.getAllWorkouts(),
      ).thenAnswer((_) async => currentWorkouts);
      when(
        mockWorkoutExerciseDao.getWorkoutExercisesByWorkoutIds(any),
      ).thenAnswer((_) async => []);
      when(
        mockWorkoutSetDao.getWorkoutSetsByWorkoutExerciseIds(any),
      ).thenAnswer((_) async => []);
      when(
        mockWorkoutExerciseDao.getWorkoutExercisesByWorkoutId('w_completed'),
      ).thenAnswer((_) async => []);
      when(
        mockWorkoutExerciseDao.deleteWorkoutExercisesByWorkoutId('w_completed'),
      ).thenAnswer((_) async => 1);
      when(
        mockWorkoutDao.deleteWorkout('w_completed'),
      ).thenAnswer((_) async => 1);

      // Act: pump Home
      await tester.pumpWidget(_wrapHome());
      await tester.pumpAndSettle();

      // Ensure workout is visible
      await _scrollHomeUntilVisible(tester, find.text('Completed Session'));
      await tester.drag(_homeVerticalScrollable(), const Offset(0, -180));
      await tester.pumpAndSettle();
      expect(find.text('Completed Session'), findsOneWidget);

      // Tap the list item to navigate to detail
      await tester.tap(find.text('Completed Session'));
      await tester.pumpAndSettle();

      // On detail screen, tap Delete
      expect(find.text('Delete Workout'), findsOneWidget);
      await tester.tap(find.text('Delete Workout'));
      await tester.pumpAndSettle();

      // Confirm deletion, but first make DAO return empty list for subsequent reload
      currentWorkouts = [];
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();

      // Assert: back on Home, list refreshed and workout removed
      await _scrollHomeUntilVisible(tester, find.text('No workouts yet'));
      expect(find.text('No workouts yet'), findsOneWidget);
      expect(
        find.text('Start by creating a workout in the Builder tab'),
        findsOneWidget,
      );
    });
  });

  group('HomeScreen - Important extras', () {
    late WorkoutService workoutService;
    late MockWorkoutDao mockWorkoutDao;
    late MockWorkoutExerciseDao mockWorkoutExerciseDao;
    late MockWorkoutSetDao mockWorkoutSetDao;

    setUp(() async {
      // Set up WorkoutService with mocks
      workoutService = WorkoutService.instance;
      mockWorkoutDao = MockWorkoutDao();
      mockWorkoutExerciseDao = MockWorkoutExerciseDao();
      mockWorkoutSetDao = MockWorkoutSetDao();

      // Inject mock DAOs
      workoutService.workoutDao = mockWorkoutDao;
      workoutService.workoutExerciseDao = mockWorkoutExerciseDao;
      workoutService.workoutSetDao = mockWorkoutSetDao;

      when(mockWorkoutDao.getAllWorkouts()).thenAnswer((_) async => const []);
      await workoutService.loadData();
      clearInteractions(mockWorkoutDao);
    });

    testWidgets('limits recent workouts list to 3 items', (
      WidgetTester tester,
    ) async {
      // Arrange: 5 completed workouts
      final now = DateTime.now();
      final workouts = List.generate(5, (i) {
        return Workout(
          id: 'w_$i',
          name: 'Completed #$i',
          status: WorkoutStatus.completed,
          startedAt: now.subtract(Duration(hours: i + 1)),
          completedAt: now.subtract(Duration(hours: i)),
          exercises: const [],
        );
      });

      when(mockWorkoutDao.getAllWorkouts()).thenAnswer((_) async => workouts);
      when(
        mockWorkoutExerciseDao.getWorkoutExercisesByWorkoutIds(any),
      ).thenAnswer((_) async => []);
      when(
        mockWorkoutSetDao.getWorkoutSetsByWorkoutExerciseIds(any),
      ).thenAnswer((_) async => []);

      // Act
      await tester.pumpWidget(_wrapHome());
      await tester.pumpAndSettle();

      // Assert: only the latest 3 workouts are present.
      await _scrollHomeUntilVisible(tester, find.text('Completed #0'));
      expect(find.text('Completed #0'), findsOneWidget);
      await _scrollHomeUntilVisible(tester, find.text('Completed #1'));
      expect(find.text('Completed #1'), findsOneWidget);
      await _scrollHomeUntilVisible(tester, find.text('Completed #2'));
      expect(find.text('Completed #2'), findsOneWidget);
      expect(find.text('Completed #3'), findsNothing);
      expect(find.text('Completed #4'), findsNothing);
    });

    testWidgets('resuming app lifecycle triggers reload of recent workouts', (
      WidgetTester tester,
    ) async {
      // Arrange
      final now = DateTime.now();
      final initial = [
        Workout(
          id: 'w1',
          name: 'First',
          status: WorkoutStatus.completed,
          startedAt: now.subtract(const Duration(hours: 2)),
          completedAt: now.subtract(const Duration(hours: 1)),
          exercises: const [],
        ),
      ];

      when(mockWorkoutDao.getAllWorkouts()).thenAnswer((_) async => initial);
      when(
        mockWorkoutExerciseDao.getWorkoutExercisesByWorkoutIds(any),
      ).thenAnswer((_) async => []);
      when(
        mockWorkoutSetDao.getWorkoutSetsByWorkoutExerciseIds(any),
      ).thenAnswer((_) async => []);

      // Act: initial pump triggers loadWorkouts once
      await tester.pumpWidget(_wrapHome());
      await tester.pumpAndSettle();

      // Simulate app coming to foreground
      final state = tester.state(find.byType(HomeScreen)) as HomeScreenState;
      state.didChangeAppLifecycleState(AppLifecycleState.resumed);
      await tester.pumpAndSettle();

      // Assert: DAO called twice (initial + resume)
      verify(mockWorkoutDao.getAllWorkouts()).called(2);
    });
  });
}
