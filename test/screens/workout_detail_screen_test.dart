import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:zenith/models/workout.dart';
import 'package:zenith/services/exercise_service.dart';
import 'package:zenith/models/muscle_group.dart';
import 'package:zenith/models/exercise.dart';
import 'package:zenith/models/workout_exercise.dart';
import 'package:zenith/models/workout_set.dart';
import 'package:zenith/screens/workout_detail_screen.dart';
import 'package:zenith/services/workout_service.dart';

import '../helpers/fake_workout_history.dart';

Widget _wrap(Widget child) {
  return MaterialApp(
    theme: ThemeData(splashFactory: NoSplash.splashFactory),
    home: child,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('WorkoutDetailScreen - Mood', () {
    testWidgets('renders persisted mood instead of neutral fallback', (
      WidgetTester tester,
    ) async {
      final now = DateTime.now();
      final workout = Workout(
        id: 'mood-workout',
        name: 'Mood Session',
        status: WorkoutStatus.completed,
        startedAt: now.subtract(const Duration(hours: 1)),
        completedAt: now,
        mood: 5,
        exercises: const [],
      );

      await tester.pumpWidget(_wrap(WorkoutDetailScreen(workout: workout)));
      await tester.pumpAndSettle();

      expect(find.text('Mood: Excellent'), findsOneWidget);
      expect(find.byIcon(Icons.sentiment_very_satisfied), findsOneWidget);
      expect(find.text('Mood: Neutral'), findsNothing);
    });
  });

  testWidgets('a deleted exercise keeps its name', (tester) async {
    ExerciseService.instance.setDependenciesForTesting(
      seedExercises: [
        Exercise(
          slug: 'custom-wall-sit',
          name: 'Wall Sit',
          primaryMuscleGroup: MuscleGroup.quads,
          secondaryMuscleGroups: const [],
          instructions: const [],
          equipment: 'None',
          image: '',
          animation: '',
          isCustom: true,
          isArchived: true,
        ),
      ],
    );
    addTearDown(ExerciseService.instance.resetForTesting);
    final workout = Workout(
      id: 'w-archived',
      name: 'Legs',
      status: WorkoutStatus.completed,
      startedAt: DateTime(2026, 6, 1, 12),
      completedAt: DateTime(2026, 6, 1, 13),
      exercises: [
        WorkoutExercise(
          workoutId: 'w-archived',
          exerciseSlug: 'custom-wall-sit',
          sets: const [],
        ),
      ],
    );

    await tester.pumpWidget(_wrap(WorkoutDetailScreen(workout: workout)));
    await tester.pumpAndSettle();

    expect(find.text('Wall Sit'), findsOneWidget);
    expect(find.text('custom-wall-sit'), findsNothing);
  });

  group('WorkoutDetailScreen - Delete Workout', () {
    testWidgets('Delete asks first and then removes the workout', (
      WidgetTester tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      final start = DateTime(2026, 6, 1, 12);
      final workout = Workout(
        id: 'w1',
        name: 'Completed Session',
        status: WorkoutStatus.completed,
        startedAt: start,
        completedAt: start.add(const Duration(hours: 1)),
      );
      final history = FakeWorkoutHistory.install([workout]);
      await WorkoutService.instance.loadData();
      await tester.pumpWidget(_wrap(WorkoutDetailScreen(workout: workout)));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Delete Workout'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete Workout'));
      await tester.pumpAndSettle();
      expect(find.text('Delete Workout?'), findsOneWidget);
      expect(history.workouts, hasLength(1));

      await tester.tap(find.widgetWithText(CupertinoDialogAction, 'Delete'));
      await tester.pumpAndSettle();
      expect(history.workouts, isEmpty);
      expect(WorkoutService.instance.workouts, isEmpty);
    });
  });

  group('WorkoutDetailScreen - Set Details', () {
    testWidgets('renders goal and actual values for completed sets', (
      WidgetTester tester,
    ) async {
      final now = DateTime.now();
      final workout = Workout(
        id: 'w-detail',
        name: 'Detailed Session',
        status: WorkoutStatus.completed,
        startedAt: now.subtract(const Duration(hours: 2)),
        completedAt: now,
        exercises: [
          WorkoutExercise(
            id: 'exercise-1',
            workoutId: 'w-detail',
            exerciseSlug: 'bench-press',
            sets: [
              WorkoutSet(
                workoutExerciseId: 'exercise-1',
                setIndex: 0,
                targetReps: 8,
                targetWeight: 80.0,
                actualReps: 6,
                actualWeight: 82.5,
                isCompleted: true,
              ),
            ],
          ),
        ],
      );

      await tester.pumpWidget(_wrap(WorkoutDetailScreen(workout: workout)));
      await tester.pumpAndSettle();

      expect(
        find.byWidgetPredicate(
          (widget) =>
              widget is RichText &&
              widget.text.toPlainText() == 'Goal: 8 reps @ 80.0 kg',
        ),
        findsOneWidget,
      );
      expect(
        find.byWidgetPredicate(
          (widget) =>
              widget is RichText &&
              widget.text.toPlainText() == 'Actual: 6 reps @ 82.5 kg',
        ),
        findsOneWidget,
      );
    });

    testWidgets('renders workout notes when present', (
      WidgetTester tester,
    ) async {
      final now = DateTime.now();
      final workout = Workout(
        id: 'notes-workout',
        name: 'Notes Session',
        status: WorkoutStatus.completed,
        startedAt: now.subtract(const Duration(hours: 2)),
        completedAt: now,
        notes: 'Focus on controlled tempo',
        exercises: const [],
      );

      await tester.pumpWidget(_wrap(WorkoutDetailScreen(workout: workout)));
      await tester.pumpAndSettle();

      expect(find.text('Notes'), findsOneWidget);
      expect(find.text('Focus on controlled tempo'), findsOneWidget);
    });
  });
}
