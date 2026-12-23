import 'package:material_ui/material_ui.dart';

import '../../domain/exercise.dart';
import '../../domain/plan.dart';
import '../../domain/profile.dart';
import '../../domain/session.dart';
import '../../domain/wording.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/press.dart';
import '../../ui/training.dart';

const _height = 56.0;

/// An exercise of the workout that is not open.
class ClosedExerciseRow extends StatelessWidget {
  const ClosedExerciseRow({
    required this.exercise,
    required this.unit,
    required this.first,
    required this.onTap,
    super.key,
  });
  final SessionExercise exercise;
  final WeightUnit unit;
  final bool first;
  final VoidCallback onTap;

  /// `4 × 8`, or for cardio `10 min` before and `10:24` after.
  String get _summary {
    if (exercise.exercise.kind == ExerciseKind.cardio) return _cardio;
    return setsText([
      for (final set in exercise.sets) SetEntry(reps: set.planned.reps),
    ], unit);
  }

  String get _cardio {
    var done = 0;
    var planned = 0;
    for (final set in exercise.sets) {
      done += set.logged?.seconds ?? 0;
      planned += set.planned.seconds;
    }
    if (done > 0) return clockText(Duration(seconds: done));
    return planned > 0 ? hoursText((planned / 60).round()) : '';
  }

  @override
  Widget build(BuildContext context) {
    final done = exercise.isDone;
    return _WorkoutRow(
      label: exercise.exercise.name,
      value: done ? '$_summary, done' : _summary,
      mark: done ? RailMark.done : RailMark.open,
      first: first,
      title: exercise.exercise.name,
      summary: _summary,
      onTap: onTap,
    );
  }
}

class AddExerciseRow extends StatelessWidget {
  const AddExerciseRow({required this.first, required this.onTap, super.key});
  final bool first;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => _WorkoutRow(
    label: 'Add exercise',
    mark: RailMark.add,
    first: first,
    last: true,
    title: 'Add exercise',
    onTap: onTap,
  );
}

class _WorkoutRow extends StatelessWidget {
  const _WorkoutRow({
    required this.label,
    required this.mark,
    required this.first,
    required this.title,
    required this.onTap,
    this.value,
    this.summary,
    this.last = false,
  });
  final String label;
  final String? value;
  final RailMark mark;
  final bool first;
  final bool last;
  final String title;
  final String? summary;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ZTap(
    label: label,
    value: value,
    corner: ZSize.iconCorner,
    onTap: onTap,
    child: ExerciseRail(
      mark: mark,
      first: first,
      last: last,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: _height),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(0, 6, 20, 6),
          child: Row(
            spacing: 12,
            children: [
              Expanded(
                child: Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: ZText.name,
                ),
              ),
              if (summary case final summary?)
                // A long list of reps gives way before the name does.
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 140),
                  child: Text(
                    summary,
                    textAlign: TextAlign.end,
                    style: ZText.small.copyWith(color: context.z.inkSoft),
                  ),
                ),
            ],
          ),
        ),
      ),
    ),
  );
}
