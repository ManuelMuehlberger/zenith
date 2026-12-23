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

CoverSpec _cover(CoverStyle style, CoverColor color, List<int> sets) {
  // Bloom and rings only read the sets, the mosaic also the muscles.
  const families = [CoverFamily.chest, CoverFamily.shoulders];
  return CoverSpec(
    style: style,
    color: color,
    exercises: [
      for (final (i, count) in sets.indexed)
        CoverExercise(family: families[i % 2], sets: count, firstReps: 8),
    ],
  );
}

/// The choices with their pictures. Null is an own workout.
final List<(StarterPlan?, String, String, CoverSpec?)> _choices = [
  (null, 'Build my own', 'Any exercises you like', null),
  (
    StarterPlan.pushPullLegs,
    'Push, pull, legs',
    '3 workouts ready to use',
    _cover(CoverStyle.mosaic, CoverColor.orange, [4, 3, 3, 3]),
  ),
  (
    StarterPlan.fullBody,
    'Full body',
    '2 workouts ready to use',
    _cover(CoverStyle.bloom, CoverColor.night, [3, 3, 3, 2]),
  ),
  (
    StarterPlan.upperLower,
    'Upper, lower',
    '2 workouts ready to use',
    _cover(CoverStyle.rings, CoverColor.orange, [3, 3, 3, 2]),
  ),
];

/// How to start: empty, or with ready-made workouts.
// policy: allow-public-api a step of the first start.
class PlanStep extends StatelessWidget {
  const PlanStep({required this.selected, required this.onSelected, super.key});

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
    (StarterPlan?, String, String, CoverSpec?) choice, {
    required bool divided,
  }) {
    final (plan, title, subtitle, cover) = choice;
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
              if (cover == null)
                _plus(context)
              else
                WorkoutCover(cover, size: ZSize.coverInRow),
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
