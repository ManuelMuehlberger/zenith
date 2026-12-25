import 'package:material_ui/material_ui.dart';

import '../../domain/cover_spec.dart';
import '../../domain/wording.dart';
import '../../domain/workout_groups.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/controls.dart';
import '../../ui/cover.dart';
import '../../ui/press.dart';

const _coverSize = 48.0;

/// The line around the chosen cover and the room for it around all others.
const _ring = 3.0;
const _gap = 2.0;
const _corner = 16.0;

/// The widths of one workout: at normal text size and at most.
const _width = 72.0;
const _widest = 128.0;

/// "Push day, 83 times"
String timesOfText(WorkoutGroup group) =>
    '${group.name}, ${countText(group.times, 'time')}';

/// "All" and then each workout of the history as its cover, in a row that runs
/// off the screen on the right.
class WorkoutFilter extends StatelessWidget {
  const WorkoutFilter({
    required this.groups,
    required this.chosen,
    required this.onChosen,
    super.key,
  });
  final List<WorkoutGroup> groups;

  /// Null shows all.
  final WorkoutGroup? chosen;

  /// Null for all.
  final ValueChanged<WorkoutGroup?> onChosen;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.textScalerOf(
      context,
    ).scale(_width).clamp(_width, _widest);
    return SingleChildScrollView(
      // Stays where it was after the page was scrolled far down.
      key: const PageStorageKey('workout filter'),
      scrollDirection: Axis.horizontal,
      // Past the margin of the page, to the edge of the screen.
      clipBehavior: Clip.none,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 8,
        children: [
          Padding(
            // Level with the middle of the covers.
            padding: const EdgeInsets.only(
              top: (_coverSize - ZSize.touch) / 2 + _ring + _gap,
            ),
            child: ZChip(
              'All',
              selected: chosen == null,
              onPressed: () => onChosen(null),
            ),
          ),
          for (final group in groups)
            SizedBox(
              key: ValueKey(group.latest.id),
              width: width,
              child: _Workout(
                group,
                selected: group.latest.id == chosen?.latest.id,
                // A second tap goes back to all.
                onTap: () => onChosen(
                  group.latest.id == chosen?.latest.id ? null : group,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Workout extends StatelessWidget {
  const _Workout(this.group, {required this.selected, required this.onTap});
  final WorkoutGroup group;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ZTap(
    label: timesOfText(group),
    selected: selected,
    corner: _corner,
    onTap: onTap,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      spacing: 4,
      children: [
        // The line, not only a colour, says which one is chosen.
        Container(
          padding: const EdgeInsets.all(_gap),
          decoration: BoxDecoration(
            border: Border.all(
              color: context.z.ink.withValues(alpha: selected ? 1 : 0),
              width: _ring,
            ),
            borderRadius: const BorderRadius.all(Radius.circular(_corner)),
          ),
          child: WorkoutCover(group.latest.cover, size: _coverSize),
        ),
        Text(
          group.name,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: ZText.tiny.copyWith(
            color: context.z.ink,
            fontVariations: [FontVariation('wght', selected ? 750 : 400)],
          ),
        ),
      ],
    ),
  );
}
