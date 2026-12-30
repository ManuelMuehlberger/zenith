import 'package:material_ui/material_ui.dart';

import '../domain/cover_spec.dart';
import '../domain/session.dart';
import '../domain/set_kind.dart';
import '../domain/stores.dart';
import '../theme/palettes.dart';
import '../theme/zenith_tokens.dart';
import '../ui/cover.dart';
import '../ui/navigation.dart';
import '../ui/second_ticker.dart';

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
    final id = exerciseUp(
      workout,
      resting: session.rest != null,
      restSetId: session.restSetId,
    );
    final current = workout.exercises.where((e) => e.id == id).firstOrNull;
    final sets = current?.sets ?? const <SessionSet>[];
    final kinds = current?.kinds ?? const <SetKind>[];
    // The open set, after the last one the last normal one.
    var up = sets.indexWhere((s) => s.logged == null);
    if (up < 0) up = kinds.lastIndexOf(SetKind.normal);
    if (up < 0) up = sets.length - 1;
    final time = now();
    // The store drops a rest 10 s after it ended.
    final timer = session.rest;
    final left = timer?.endsAt.difference(time) ?? Duration.zero;
    final resting = left > Duration.zero;
    return ZRunningBar(
      workoutName: workout.name,
      title: current?.exercise.name ?? workout.name,
      subtitle: sets.isEmpty ? 'No exercises yet' : setPlace(kinds, up),
      cover: WorkoutCover(workout.cover, size: ZSize.coverInRow),
      tint: context.art.running.coverTints[workout.color.index],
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
