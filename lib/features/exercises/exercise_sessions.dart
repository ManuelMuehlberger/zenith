import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../domain/exercise.dart';
import '../../domain/insights.dart';
import '../../domain/profile.dart';
import '../../domain/wording.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/fold_row.dart';
import '../../ui/lift_row.dart';
import '../../ui/surfaces.dart';
import '../../ui/unfold.dart';
import 'exercise_measure.dart';

/// The workouts with the exercise, newest first. More than a few unfold below
/// the latest three.
class ExerciseSessions extends StatelessWidget {
  ExerciseSessions({
    required this.sessions,
    required this.unit,
    required this.today,
    required this.open,
    required this.onToggle,
    this.equipment,
    super.key,
  });

  /// Oldest first.
  final List<ExerciseSession> sessions;
  final WeightUnit unit;
  final DateTime today;

  /// Whether all of them are shown.
  final bool open;
  final VoidCallback onToggle;

  /// Of the exercise, so that added weight is written with its `+`.
  final Equipment? equipment;

  static const _latest = 3;

  @override
  Widget build(BuildContext context) {
    // A single row more takes no more room than the one that unfolds it.
    final folds = sessions.length > _latest + 1;
    final newest = sessions.reversed;
    return ZCard(
      padding: const EdgeInsets.fromLTRB(
        ZSize.cardPadding,
        0,
        ZSize.cardPadding - LiftRow.overhang,
        4,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (index, session)
              in (folds ? newest.take(_latest) : newest).indexed)
            _row(context, session, line: index > 0),
          if (folds) ...[
            ZUnfold(
              open: open,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final session in newest.skip(_latest))
                    _row(context, session),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(right: LiftRow.overhang),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(height: 1, color: context.z.line),
                  ZFoldRow(
                    open
                        ? 'Fewer'
                        : 'All ${countText(sessions.length, 'workout')}',
                    open: open,
                    onTap: onToggle,
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// Without any weight the reps or times stand at the right. Worked out once,
  /// as it may go through all workouts.
  late final double _weightWidth =
      sessions.any((s) => topWeightText(s.sets, unit).isNotEmpty) ? 78 : 0;

  Widget _row(
    BuildContext context,
    ExerciseSession session, {
    bool line = true,
  }) => LiftRow(
    name: dayText(session.workout.startedAt, today),
    detail: repsOnlyText(session.sets, unit),
    value: topWeightText(session.sets, unit, equipment: equipment),
    valueWidth: _weightWidth,
    line: line,
    onTap: () => unawaited(Routes.pastWorkout(context, session.workout.id)),
  );
}
