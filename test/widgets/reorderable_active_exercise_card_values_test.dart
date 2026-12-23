import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/models/workout_exercise.dart';
import 'package:zenith/models/workout_set.dart';
import 'package:zenith/theme/app_theme.dart';
import 'package:zenith/widgets/reorderable_active_exercise_card.dart';

void main() {
  WorkoutExercise exercise(WorkoutSet set) => WorkoutExercise(
    id: 'exercise',
    workoutId: 'workout',
    exerciseSlug: 'bench-press',
    sets: [set],
  );

  final empty = WorkoutSet(
    id: 'set',
    workoutExerciseId: 'exercise',
    setIndex: 0,
    targetReps: 10,
    targetWeight: 60,
  );

  Future<List<Set<SetValue>>> pumpCard(
    WidgetTester tester,
    WorkoutSet set,
  ) async {
    final cleared = <Set<SetValue>>[];
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: ReorderableActiveExerciseCard(
            exercise: exercise(set),
            weightUnit: 'kg',
            expandedNotes: const {},
            exerciseIndex: 0,
            isReorderMode: false,
            onToggleNotes: (_) {},
            onUpdateSet:
                (
                  exerciseId,
                  setId, {
                  reps,
                  weight,
                  durationSeconds,
                  difficulty,
                  isCompleted,
                  cleared = const <SetValue>{},
                }) {},
            onToggleSetCompletion: (_, _) {},
            onAddSet: () {},
            onRemoveSet: (_) {},
            workoutColor: AppTheme.light.colorScheme.primary,
            workoutStartedAt: DateTime(2026),
          ),
        ),
      ),
    );
    return cleared;
  }

  List<String> fieldTexts(WidgetTester tester) => [
    for (final field in tester.widgetList<TextField>(find.byType(TextField)))
      field.controller!.text,
  ];

  testWidgets('shows the values filled in when the set is ticked', (
    tester,
  ) async {
    await pumpCard(tester, empty);
    expect(fieldTexts(tester), ['', '']);

    await pumpCard(
      tester,
      empty.copyWith(actualReps: 10, actualWeight: 60.0, isCompleted: true),
    );

    expect(fieldTexts(tester), ['10', '60.0']);
  });

  testWidgets('shows a stored 0, unlike an empty value', (tester) async {
    await pumpCard(tester, empty.copyWith(actualReps: 0, actualWeight: 0.0));

    expect(fieldTexts(tester), ['0', '0.0']);
  });
}
