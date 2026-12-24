import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../domain/exercise.dart';
import '../../domain/insights.dart';
import '../../domain/profile.dart';
import '../../domain/wording.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/surfaces.dart';
import 'exercise_measure.dart';
import 'lift_row.dart';

/// The latest workouts with the exercise, newest first.
class ExerciseSessions extends StatelessWidget {
  const ExerciseSessions({
    required this.sessions,
    required this.unit,
    required this.today,
    this.equipment,
    super.key,
  });

  /// Oldest first.
  final List<ExerciseSession> sessions;
  final WeightUnit unit;
  final DateTime today;

  /// Of the exercise, so that added weight is written with its `+`.
  final Equipment? equipment;

  static const _shown = 8;

  @override
  Widget build(BuildContext context) => ZCard(
    padding: const EdgeInsets.fromLTRB(
      ZSize.cardPadding,
      0,
      ZSize.cardPadding - LiftRow.overhang,
      4,
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (index, session) in sessions.reversed.take(_shown).indexed)
          LiftRow(
            name: dayText(session.workout.startedAt, today),
            detail: repsOnlyText(session.sets, unit),
            value: topWeightText(session.sets, unit, equipment: equipment),
            valueWidth: 78,
            line: index > 0,
            onTap: () =>
                unawaited(Routes.pastWorkout(context, session.workout.id)),
          ),
      ],
    ),
  );
}
