import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../domain/cover.dart';
import '../domain/session.dart';
import '../features/home/home_page.dart';
import '../features/insights/insights_page.dart';
import '../features/workouts/workouts_page.dart';
import '../theme/zenith_tokens.dart';
import '../ui/cover.dart';
import '../ui/navigation.dart';
import '../ui/surfaces.dart';
import 'app_scope.dart';
import 'app_state.dart';
import 'routes.dart';

/// The three tabs with the running bar and the tab bar below them.
class AppShell extends StatelessWidget {
  const AppShell({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppState.of(context);
    final session = AppScope.of(context).session;
    return ListenableBuilder(
      listenable: Listenable.merge([state.tab, session]),
      builder: (context, _) => Scaffold(
        backgroundColor: context.z.page,
        body: Column(
          children: [
            Expanded(
              // The bars below already keep clear of the bottom edge.
              child: MediaQuery.removePadding(
                context: context,
                removeBottom: true,
                child: IndexedStack(
                  index: state.tab.value.index,
                  children: const [HomePage(), WorkoutsPage(), InsightsPage()],
                ),
              ),
            ),
            ZNoteFloor(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (session.current case final workout?)
                    _runningBar(context, workout),
                  ZTabBar(
                    selected: state.tab.value,
                    onSelected: (tab) => state.tab.value = tab,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Without rest time and cover picture until S15.
  Widget _runningBar(BuildContext context, RunningWorkout workout) {
    final current = workout.exercises
        .where((e) => e.id == workout.currentExerciseId)
        .firstOrNull;
    final logged = current?.sets.where((s) => s.logged != null).length ?? 0;
    final total = current?.sets.length ?? 0;
    return ZRunningBar(
      workoutName: workout.name,
      title: current?.exercise.name ?? workout.name,
      subtitle: total == 0
          ? 'No exercises yet'
          : 'Set ${(logged + 1).clamp(1, total)} of $total',
      cover: WorkoutCover(
        CoverSpec(style: workout.style, color: workout.color),
        size: ZSize.coverInRow,
      ),
      onTap: () => unawaited(Routes.runningWorkout(context)),
    );
  }
}
