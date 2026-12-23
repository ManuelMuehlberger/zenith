import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/models/workout.dart';
import 'package:zenith/models/workout_achievement.dart';
import 'package:zenith/screens/workout_history_screen.dart';
import 'package:zenith/widgets/timeline/award_balloons.dart';

import '../helpers/fake_workout_history.dart';

void main() {
  testWidgets(
    'collapsed month row shows monthly awards and opens award sheet',
    (tester) async {
      final completedAt = DateTime(2026, 6, 2, 18);
      final workout = Workout(
        id: 'workout-1',
        name: 'Awarded Session',
        status: WorkoutStatus.completed,
        startedAt: completedAt.subtract(const Duration(hours: 1)),
        completedAt: completedAt,
      );
      final achievements = List.generate(
        5,
        (index) => WorkoutAchievement(
          id: 'achievement-$index',
          workoutId: workout.id,
          ruleId: 'rule-$index',
          type: WorkoutAchievementType.highVolume,
          title: 'Award $index',
          reason: 'Reason $index',
          earnedAt: completedAt,
        ),
      );

      FakeWorkoutHistory.install([
        workout.copyWith(achievements: achievements),
      ]);

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(splashFactory: NoSplash.splashFactory),
          home: const WorkoutHistoryScreen(),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('June 2026'), findsOneWidget);
      expect(find.text('+2'), findsOneWidget);
      expect(find.byType(AwardBalloons), findsOneWidget);

      await tester.tap(find.byType(AwardBalloons));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Award 0'), findsOneWidget);
      expect(find.text('Reason 0'), findsOneWidget);
    },
  );
}
