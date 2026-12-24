import 'package:material_ui/material_ui.dart';

import '../../domain/cover.dart';
import '../../domain/plan.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/controls.dart';
import '../../ui/cover.dart';
import '../../ui/icons.dart';
import '../../ui/press.dart';
import '../../ui/surfaces.dart';

const _rowHeight = 76.0;

/// The exercises of the first workout of each set, as far as its cover reads
/// them: the family, the sets and their reps.
const _firstWorkouts = {
  StarterPlan.pushPullLegs: [
    (CoverFamily.chest, 4, 8),
    (CoverFamily.shoulders, 3, 8),
    (CoverFamily.chest, 3, 10),
    (CoverFamily.shoulders, 3, 12),
    (CoverFamily.arms, 3, 12),
  ],
  StarterPlan.fullBody: [
    (CoverFamily.legs, 3, 8),
    (CoverFamily.chest, 3, 8),
    (CoverFamily.back, 3, 8),
    (CoverFamily.shoulders, 3, 12),
    (CoverFamily.arms, 2, 12),
  ],
  StarterPlan.upperLower: [
    (CoverFamily.chest, 4, 8),
    (CoverFamily.back, 4, 8),
    (CoverFamily.shoulders, 3, 10),
    (CoverFamily.back, 3, 10),
    (CoverFamily.arms, 3, 12),
    (CoverFamily.arms, 3, 12),
  ],
};

/// The choices. Null is an own workout.
const _choices = [
  (null, 'Build my own', 'Any exercises you like'),
  (StarterPlan.pushPullLegs, 'Push, pull, legs', '3 workouts ready to use'),
  (StarterPlan.fullBody, 'Full body', '2 workouts ready to use'),
  (StarterPlan.upperLower, 'Upper, lower', '2 workouts ready to use'),
];

/// How to start: empty, or with ready-made workouts.
// policy: allow-public-api a step of the first start.
class PlanStep extends StatelessWidget {
  const PlanStep({
    required this.next,
    required this.selected,
    required this.onSelected,
    super.key,
  });

  /// A new workout of the store: the first ready-made one gets its style and
  /// colour.
  final WorkoutPlan next;

  /// Null for an own workout.
  final StarterPlan? selected;
  final ValueChanged<StarterPlan?> onSelected;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 22),
    child: ZCard(
      padding: const EdgeInsets.symmetric(horizontal: ZSize.cardPadding),
      child: Semantics(
        container: true,
        explicitChildNodes: true,
        label: 'Your first workouts',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (i, choice) in _choices.indexed)
              _row(context, choice, divided: i > 0),
          ],
        ),
      ),
    ),
  );

  Widget _row(
    BuildContext context,
    (StarterPlan?, String, String) choice, {
    required bool divided,
  }) {
    final (plan, title, subtitle) = choice;
    final exercises = _firstWorkouts[plan];
    final on = plan == selected;
    void pick() => onSelected(plan);
    return Semantics(
      container: true,
      checked: on,
      inMutuallyExclusiveGroup: true,
      label: '$title, $subtitle',
      onTap: pick,
      excludeSemantics: true,
      child: ZPress(
        onTap: pick,
        corner: ZSize.iconCorner,
        child: Container(
          constraints: const BoxConstraints(minHeight: _rowHeight),
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: divided
              ? BoxDecoration(
                  border: Border(top: BorderSide(color: context.z.line)),
                )
              : null,
          child: Row(
            spacing: 14,
            children: [
              if (exercises == null)
                _plus(context)
              else
                WorkoutCover(_cover(exercises), size: ZSize.coverInRow),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(title, style: ZText.name),
                    Text(
                      subtitle,
                      style: ZText.small.copyWith(color: context.z.inkSoft),
                    ),
                  ],
                ),
              ),
              ZRadio(selected: on),
            ],
          ),
        ),
      ),
    );
  }

  CoverSpec _cover(List<(CoverFamily, int, int)> exercises) => CoverSpec(
    style: next.style,
    color: next.color,
    exercises: [
      for (final (family, sets, reps) in exercises)
        CoverExercise(family: family, sets: sets, firstReps: reps),
    ],
  );

  Widget _plus(BuildContext context) => Container(
    width: ZSize.coverInRow,
    height: ZSize.coverInRow,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: context.z.page,
      borderRadius: const BorderRadius.all(Radius.circular(ZSize.iconCorner)),
    ),
    child: const ZGlyph(ZIcon.add, size: 22),
  );
}
