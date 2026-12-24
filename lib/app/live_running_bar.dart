import 'package:material_ui/material_ui.dart';

import '../domain/cover_spec.dart';
import '../domain/session.dart';
import '../domain/stores.dart';
import '../features/running/second_ticker.dart';
import '../theme/zenith_tokens.dart';
import '../ui/cover.dart';
import '../ui/navigation.dart';

/// The running bar with its clock. Only the bar is rebuilt each second.
class LiveRunningBar extends StatelessWidget {
  const LiveRunningBar({
    required this.workout,
    required this.session,
    required this.now,
    required this.onTap,
    super.key,
  });
  final RunningWorkout workout;
  final SessionStore session;
  final Clock now;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: SecondTicker(
      // The seconds of a rest end on its end, else on the start.
      anchor: session.rest?.endsAt ?? workout.startedAt,
      now: now,
      builder: _bar,
    ),
  );

  Widget _bar(BuildContext context) {
    final current = workout.exercises
        .where((e) => e.id == workout.currentExerciseId)
        .firstOrNull;
    final logged = current?.sets.where((s) => s.logged != null).length ?? 0;
    final total = current?.sets.length ?? 0;
    final time = now();
    // The store drops a rest 10 s after it ended.
    final timer = session.rest;
    final left = timer?.endsAt.difference(time) ?? Duration.zero;
    final resting = left > Duration.zero;
    return ZRunningBar(
      workoutName: workout.name,
      title: current?.exercise.name ?? workout.name,
      subtitle: total == 0
          ? 'No exercises yet'
          : 'Set ${(logged + 1).clamp(1, total)} of $total',
      cover: WorkoutCover(workout.cover, size: ZSize.coverInRow, ring: true),
      // Rounded up like the rest on the page, so that both show the same.
      rest: resting ? _wholeSeconds(left) : null,
      restShare: resting
          ? left.inMicroseconds /
                timer!.endsAt.difference(timer.startedAt).inMicroseconds
          : 0,
      restOver: timer != null && !resting,
      elapsed: time.difference(workout.startedAt),
      onTap: onTap,
    );
  }

  Duration _wholeSeconds(Duration left) => Duration(
    seconds: (left.inMicroseconds / Duration.microsecondsPerSecond).ceil(),
  );
}
