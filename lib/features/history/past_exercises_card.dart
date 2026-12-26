import 'package:material_ui/material_ui.dart';

import '../../domain/exercise.dart';
import '../../domain/history.dart';
import '../../domain/insights.dart';
import '../../domain/plan.dart';
import '../../domain/profile.dart';
import '../../domain/wording.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/awards.dart';
import '../../ui/icons.dart';
import '../../ui/medals.dart';
import '../../ui/press.dart';
import '../../ui/surfaces.dart';
import '../../ui/text_scale.dart';
import 'medal_rows.dart';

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

/// How far coloured rows reach past the padding of the card, on both sides.
const _reach = 8.0;

/// From so many tiles and coloured rows on the rows are low.
const _manyMedals = 3;

/// Every exercise with what was lifted and how that changed. A tap corrects it.
/// Those with a medal come first, on the colour of their medal.
class PastExercisesCard extends StatelessWidget {
  const PastExercisesCard(
    this.workout, {
    required this.summary,
    required this.today,
    required this.unit,
    required this.onCorrect,
    this.medals = const [],
    this.onMedal,
    super.key,
  });
  final PastWorkout workout;
  final WorkoutSummary? summary;
  final DateTime today;
  final WeightUnit unit;
  final ValueChanged<String> onCorrect;

  /// The medals the workout reached, rarest first. New bests are in [summary].
  final List<Award> medals;
  final ValueChanged<Award>? onMedal;

  /// By the id of the first row of each exercise that won something.
  Map<String, ExerciseMedals> get _won {
    final bests = {
      for (final best in summary?.newBests ?? const <NewBest>[])
        best.exercise.id: best,
    };
    final bodies = {for (final award in medals) ?award.exerciseId: award};
    final won = <String, ExerciseMedals>{};
    for (final done in workout.exercises) {
      final id = done.exercise.id;
      final best = bests.remove(id);
      final body = bodies.remove(id);
      if (best == null && body == null) continue;
      won[done.id] = (
        best: best == null
            ? null
            : MedalLook.newBest(
                weightText(best.kg, unit, withUnit: false).replaceAll(',', ''),
                count: best.count,
              ),
        body: body,
      );
    }
    return won;
  }

  /// The change of each exercise. Without anything earlier there is none.
  Map<String, String> get _changes {
    final changes = summary?.changes ?? const <ExerciseChange>[];
    if (changes.every((change) => change.isFirstTime)) return const {};
    return {
      for (final change in changes)
        if (change.isCompared) change.exercise.id: changeText(change, unit),
    };
  }

  @override
  Widget build(BuildContext context) {
    final changes = _changes;
    final won = _won;
    final tiles = [
      for (final award in medals.reversed)
        if (award.exerciseId == null) award,
    ];
    // Two medals of one exercise share a row and count once.
    final count = tiles.length + won.length;
    final plain = [
      for (final done in workout.exercises)
        if (!won.containsKey(done.id)) done,
    ];
    final coloured = tiles.isNotEmpty || won.isNotEmpty;
    const inset = EdgeInsets.symmetric(horizontal: _reach);
    return ZCard(
      padding: EdgeInsets.fromLTRB(
        ZSize.cardPadding - _reach,
        0,
        ZSize.cardPadding - _reach,
        plain.isEmpty ? ZSize.cardPadding - _reach : 4,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(padding: inset, child: _header(context, changes.isNotEmpty)),
          if (tiles.isNotEmpty) ...[
            MedalTiles(awards: tiles, onOpen: onMedal ?? (_) {}),
            const SizedBox(height: _reach),
          ],
          for (final done in workout.exercises)
            if (won[done.id] case final medals?) ...[
              MedalRow(
                done,
                medals: medals,
                lifted: liftedText(done, done.sets, unit),
                small: count >= _manyMedals,
                onTap: () => onCorrect(done.id),
              ),
              const SizedBox(height: _reach),
            ],
          for (final (i, done) in plain.indexed)
            Padding(
              padding: inset,
              child: _Row(
                done,
                lifted: liftedText(done, done.sets, unit),
                change: changes[done.id],
                // No line next to a coloured row.
                line: i > 0 || !coloured,
                onTap: () => onCorrect(done.id),
              ),
            ),
        ],
      ),
    );
  }

  Widget _header(BuildContext context, bool changed) => Container(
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
          if (changed)
            Text(
              changeSinceText(summary?.comparedWith, today),
              style: ZText.small.copyWith(color: context.z.inkSoft),
            ),
        ],
      ),
    ),
  );
}

class _Row extends StatelessWidget {
  const _Row(
    this.done, {
    required this.lifted,
    required this.change,
    required this.line,
    required this.onTap,
  });
  final PastExercise done;
  final String lifted;
  final String? change;

  /// A line above the row.
  final bool line;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final exercise = done.exercise;
    // With large text the change moves below the name (TY7).
    final stacked = hasLargeText(context);
    final pill = change == null
        ? null
        : ZChangePill(change!, better: change!.startsWith('+'));
    return DecoratedBox(
      decoration: BoxDecoration(
        border: line ? Border(top: BorderSide(color: context.z.line)) : null,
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
