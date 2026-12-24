import 'package:material_ui/material_ui.dart';

import '../../domain/exercise.dart';
import '../../domain/history.dart';
import '../../domain/insights.dart';
import '../../domain/plan.dart';
import '../../domain/profile.dart';
import '../../domain/wording.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/icons.dart';
import '../../ui/press.dart';
import '../../ui/surfaces.dart';

/// What was lifted, as it is written: a level that is not logged is hidden.
String liftedText(PastExercise done, List<SetEntry> sets, WeightUnit unit) =>
    setsText(
      done.exercise.kind == ExerciseKind.cardio && !done.exercise.logsLevel
          ? [
              for (final set in sets)
                SetEntry.cardio(seconds: set.seconds, level: 0),
            ]
          : sets,
      unit,
      equipment: done.exercise.equipment,
    );

/// Every exercise with what was lifted and how that changed. A tap corrects it.
class PastExercisesCard extends StatelessWidget {
  const PastExercisesCard(
    this.workout, {
    required this.summary,
    required this.today,
    required this.unit,
    required this.onCorrect,
    super.key,
  });
  final PastWorkout workout;
  final WorkoutSummary? summary;
  final DateTime today;
  final WeightUnit unit;
  final ValueChanged<String> onCorrect;

  /// The change of each exercise. Without anything earlier there is none.
  Map<String, String> get _changes {
    final changes = summary?.changes ?? const <ExerciseChange>[];
    if (changes.every((change) => change.isFirstTime)) return const {};
    return {
      for (final change in changes)
        change.exercise.id: changeText(change, unit),
    };
  }

  @override
  Widget build(BuildContext context) {
    final since = summary?.comparedWith;
    final changes = _changes;
    return ZCard(
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            constraints: const BoxConstraints(minHeight: 48),
            alignment: Alignment.centerLeft,
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: SizedBox(
              width: double.infinity,
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                children: [
                  Semantics(
                    header: true,
                    child: const Text('Exercises', style: ZText.label),
                  ),
                  if (since != null)
                    Text(
                      'Change since ${dateText(since, today)}',
                      style: ZText.small.copyWith(color: context.z.inkSoft),
                    ),
                ],
              ),
            ),
          ),
          for (final done in workout.exercises)
            _Row(
              done,
              lifted: liftedText(done, done.sets, unit),
              change: changes[done.id],
              onTap: () => onCorrect(done.id),
            ),
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row(
    this.done, {
    required this.lifted,
    required this.change,
    required this.onTap,
  });
  final PastExercise done;
  final String lifted;
  final String? change;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final exercise = done.exercise;
    // With large text the change moves below the name (TY7).
    final stacked = MediaQuery.textScalerOf(context).scale(100) >= 130;
    final pill = change == null
        ? null
        : ZChangePill(change!, better: change!.startsWith('+'));
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: context.z.line)),
      ),
      child: ZTap(
        label: 'Correct ${exercise.name}, $lifted',
        value: change,
        corner: ZSize.iconCorner,
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: ZSize.rowWithPicture),
          padding: const EdgeInsets.only(top: 11, bottom: 9),
          child: Row(
            children: [
              // The square reaches a little past the edge of the rows.
              SizedBox(
                width: 44,
                height: 48,
                child: OverflowBox(
                  alignment: Alignment.centerRight,
                  minWidth: 48,
                  maxWidth: 48,
                  child: EquipmentIcon(exercise.equipment),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: stacked ? 4 : 0,
                  children: [
                    Text(
                      exercise.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: ZText.name,
                    ),
                    Text(
                      lifted,
                      style: ZText.small.copyWith(color: context.z.inkSoft),
                    ),
                    if (stacked) ?pill,
                  ],
                ),
              ),
              if (!stacked && pill != null) ...[
                const SizedBox(width: 12),
                pill,
              ],
              const SizedBox(width: 12),
              ZGlyph(ZIcon.edit, size: 20, color: context.z.inkSoft),
            ],
          ),
        ),
      ),
    );
  }
}
